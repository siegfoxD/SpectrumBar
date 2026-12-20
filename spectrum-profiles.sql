-- SpectrumBar 0.3.25: intentionally shared, passwordless nickname saves.
BEGIN;
CREATE TABLE IF NOT EXISTS public.spectrum_profiles (
  nickname text PRIMARY KEY CHECK (char_length(nickname) BETWEEN 1 AND 24 AND nickname = btrim(nickname)),
  credits bigint NOT NULL DEFAULT 0 CHECK (credits >= 0),
  boss_owned boolean NOT NULL DEFAULT false,
  boss_equipped boolean NOT NULL DEFAULT false CHECK (NOT boss_equipped OR boss_owned)
);
CREATE TABLE IF NOT EXISTS public.spectrum_credit_awards (
  match_id uuid PRIMARY KEY,
  nickname text NOT NULL REFERENCES public.spectrum_profiles(nickname),
  awarded_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE public.spectrum_profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.spectrum_credit_awards ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.spectrum_profiles, public.spectrum_credit_awards FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.spectrum_profile(p_name text, p_action text DEFAULT 'open', p_match_id uuid DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  n text := pg_catalog.btrim(p_name);
  p public.spectrum_profiles%ROWTYPE;
  inserted integer;
BEGIN
  IF n IS NULL OR pg_catalog.char_length(n) NOT BETWEEN 1 AND 24 OR n ~ '[[:cntrl:]]' THEN
    RAISE EXCEPTION 'Invalid nickname';
  END IF;
  IF p_action IS NULL OR p_action NOT IN ('open', 'reward', 'buy', 'equip', 'default') THEN
    RAISE EXCEPTION 'Invalid action';
  END IF;
  IF p_action = 'open' THEN
    INSERT INTO public.spectrum_profiles(nickname) VALUES (n) ON CONFLICT DO NOTHING;
  END IF;
  SELECT * INTO p FROM public.spectrum_profiles WHERE nickname = n FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Profile not found'; END IF;
  IF p_action = 'reward' THEN
    IF p_match_id IS NULL THEN RAISE EXCEPTION 'Missing match id'; END IF;
    INSERT INTO public.spectrum_credit_awards(match_id,nickname) VALUES (p_match_id,n) ON CONFLICT DO NOTHING;
    GET DIAGNOSTICS inserted = ROW_COUNT;
    IF inserted = 1 THEN
      UPDATE public.spectrum_profiles SET credits = credits + 200 WHERE nickname = n;
    ELSIF NOT EXISTS (SELECT 1 FROM public.spectrum_credit_awards WHERE match_id=p_match_id AND nickname=n) THEN
      RAISE EXCEPTION 'Match already assigned';
    END IF;
  ELSIF p_action = 'buy' THEN
    IF NOT p.boss_owned THEN
      IF p.credits < 600 THEN RAISE EXCEPTION 'Insufficient credits'; END IF;
      UPDATE public.spectrum_profiles SET credits=credits-600, boss_owned=true WHERE nickname=n;
    END IF;
  ELSIF p_action = 'equip' THEN
    IF NOT p.boss_owned THEN RAISE EXCEPTION 'Skin not owned'; END IF;
    UPDATE public.spectrum_profiles SET boss_equipped=true WHERE nickname=n;
  ELSIF p_action = 'default' THEN
    UPDATE public.spectrum_profiles SET boss_equipped=false WHERE nickname=n;
  END IF;
  SELECT * INTO p FROM public.spectrum_profiles WHERE nickname=n;
  RETURN pg_catalog.to_jsonb(p);
END;
$$;
REVOKE ALL ON FUNCTION public.spectrum_profile(text,text,uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.spectrum_profile(text,text,uuid) TO anon, authenticated;
COMMIT;
