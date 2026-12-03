-- Reservation-specific, idempotent opt-in enrolment. Service role only.
-- Customer consent is captured in Cloudflare D1; the private receipt prevents
-- replay or reuse of an order ID for a different email.
CREATE TABLE IF NOT EXISTS shop_private.reservation_newsletter_receipts (
  order_id text PRIMARY KEY,
  email text NOT NULL,
  consent_at timestamptz NOT NULL,
  outcome text NOT NULL CHECK(outcome IN ('subscribed','already_subscribed','suppressed')),
  processed_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE shop_private.reservation_newsletter_receipts ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON shop_private.reservation_newsletter_receipts FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION shop_private.reservation_newsletter_enroll(
  p_order_id text,p_name text,p_email text,p_consent_version text,p_consent_at bigint
) RETURNS text
LANGUAGE plpgsql SECURITY DEFINER SET search_path=''
AS $$
DECLARE
 e text := lower(btrim(coalesce(p_email,'')));
 n text := btrim(coalesce(p_name,''));
 old record;
 result text;
 approved_at timestamptz := to_timestamp(p_consent_at);
BEGIN
 IF p_order_id !~ '^HF[0-9a-f]{28}$'
   OR p_consent_version IS DISTINCT FROM 'course-booking-v1'
   OR length(n) NOT BETWEEN 1 AND 50
   OR length(e) NOT BETWEEN 3 AND 100
   OR e !~ '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$'
   OR p_consent_at IS NULL
   OR p_consent_at < extract(epoch from timestamptz '2026-12-01 00:00:00+00')::bigint
   OR approved_at > now()+interval '10 minutes'
 THEN RAISE EXCEPTION 'invalid consent payload' USING errcode='22023'; END IF;

 SELECT email,outcome INTO old FROM shop_private.reservation_newsletter_receipts
 WHERE order_id=p_order_id FOR UPDATE;
 IF FOUND THEN
  IF old.email<>e THEN RAISE EXCEPTION 'order email mismatch' USING errcode='23505'; END IF;
  RETURN old.outcome;
 END IF;
 -- Old consent cannot override a newer opt-out; a fresh explicit opt-in
 -- may renew consent, but no prechecked, old, or unchecked booking is accepted.
 IF EXISTS(SELECT 1 FROM shop_private.student_newsletter_preferences p
     WHERE lower(btrim(p.email))=e AND p.unsubscribed_at>=approved_at)
    OR EXISTS(SELECT 1 FROM shop_private.newsletter_resend_queue q
     WHERE q.email=e AND q.suppressed_at>=approved_at) THEN
   result:='suppressed';
 ELSIF EXISTS(SELECT 1 FROM public.email_subscribers s WHERE lower(btrim(s.email))=e) THEN
   result:='already_subscribed';
 ELSE
   INSERT INTO public.email_subscribers(name,email,interests,source,path,consent_at)
   VALUES(n,e,array['香氛資訊','調香課程'],'course-booking','/reservation/',approved_at)
   ON CONFLICT (lower(btrim(email))) DO NOTHING;
   IF FOUND THEN result:='subscribed';
   ELSE result:='already_subscribed'; END IF;
 END IF;
 INSERT INTO shop_private.reservation_newsletter_receipts(order_id,email,consent_at,outcome)
 VALUES(p_order_id,e,approved_at,result);
 RETURN result;
END $$;
REVOKE ALL ON FUNCTION shop_private.reservation_newsletter_enroll(text,text,text,text,bigint)
 FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION shop_private.reservation_newsletter_enroll(text,text,text,text,bigint)
 TO service_role;
CREATE OR REPLACE FUNCTION public.reservation_newsletter_enroll(
 p_order_id text,p_name text,p_email text,p_consent_version text,p_consent_at bigint
) RETURNS text
LANGUAGE sql SECURITY INVOKER SET search_path=''
AS $$ SELECT shop_private.reservation_newsletter_enroll(p_order_id,p_name,p_email,p_consent_version,p_consent_at) $$;
REVOKE ALL ON FUNCTION public.reservation_newsletter_enroll(text,text,text,text,bigint)
 FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.reservation_newsletter_enroll(text,text,text,text,bigint)
 TO service_role;
