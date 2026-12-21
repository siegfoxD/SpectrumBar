ALTER TABLE public.spectrum_profiles ADD COLUMN falcon_owned boolean NOT NULL DEFAULT false, ADD COLUMN falcon_equipped boolean NOT NULL DEFAULT false, ADD CONSTRAINT spectrum_falcon_skin_owned CHECK (NOT falcon_equipped OR falcon_owned);
CREATE OR REPLACE FUNCTION public.spectrum_profile(p_name text, p_action text DEFAULT 'open'::text, p_match_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  n text := pg_catalog.btrim(p_name);
  p public.spectrum_profiles%ROWTYPE;
  inserted integer;
BEGIN
  IF n IS NULL OR pg_catalog.char_length(n) NOT BETWEEN 1 AND 24 OR n ~ '[[:cntrl:]]' THEN
    RAISE EXCEPTION 'Invalid nickname';
  END IF;
  IF p_action IS NULL OR p_action NOT IN ('open', 'reward', 'buy_falcon', 'equip_falcon', 'default_falcon', 'buy', 'equip', 'default', 'buy_chariot', 'buy_dathir', 'buy_scarlet', 'music_scarlet', 'music_chariot', 'music_dathir', 'music_auto', 'boss_music_default', 'boss_music_alt', 'music_free_default', 'music_free_beam', 'music_free_slash', 'music_free_siren', 'music_free_buzz', 'music_free_boss', 'music_free_tini') THEN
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
  ELSIF p_action = 'buy_falcon' THEN
    IF NOT p.falcon_owned THEN
      IF p.credits < 600 THEN RAISE EXCEPTION 'Insufficient credits'; END IF;
      UPDATE public.spectrum_profiles SET credits=credits-600, falcon_owned=true WHERE nickname=n;
    END IF;
  ELSIF p_action = 'equip_falcon' THEN
    IF NOT p.falcon_owned THEN RAISE EXCEPTION 'Skin not owned'; END IF;
    UPDATE public.spectrum_profiles SET falcon_equipped=true WHERE nickname=n;
  ELSIF p_action = 'default_falcon' THEN
    UPDATE public.spectrum_profiles SET falcon_equipped=false WHERE nickname=n;
  ELSIF p_action = 'buy_chariot' THEN
    IF NOT p.music_chariot THEN
      IF p.credits < 200 THEN RAISE EXCEPTION 'Insufficient credits'; END IF;
      UPDATE public.spectrum_profiles SET credits=credits-200, music_chariot=true WHERE nickname=n;
    END IF;
  ELSIF p_action = 'buy_dathir' THEN
    IF NOT p.music_dathir THEN
      IF p.credits < 200 THEN RAISE EXCEPTION 'Insufficient credits'; END IF;
      UPDATE public.spectrum_profiles SET credits=credits-200, music_dathir=true WHERE nickname=n;
    END IF;
  ELSIF p_action = 'buy_scarlet' THEN
    IF NOT p.music_scarlet THEN
      IF p.credits < 200 THEN RAISE EXCEPTION 'Insufficient credits'; END IF;
      UPDATE public.spectrum_profiles SET credits=credits-200, music_scarlet=true WHERE nickname=n;
    END IF;
  ELSIF p_action = 'music_scarlet' THEN
    IF NOT p.music_scarlet THEN RAISE EXCEPTION 'Track not owned'; END IF;
    UPDATE public.spectrum_profiles SET music_choice='scarlet' WHERE nickname=n;
  ELSIF p_action = 'music_chariot' THEN
    IF NOT p.music_chariot THEN RAISE EXCEPTION 'Track not owned'; END IF;
    UPDATE public.spectrum_profiles SET music_choice='chariot' WHERE nickname=n;
  ELSIF p_action = 'music_dathir' THEN
    IF NOT p.music_dathir THEN RAISE EXCEPTION 'Track not owned'; END IF;
    UPDATE public.spectrum_profiles SET music_choice='dathir' WHERE nickname=n;
  ELSIF p_action = 'music_auto' THEN
    UPDATE public.spectrum_profiles SET music_choice='' WHERE nickname=n;
  ELSIF p_action IN ('music_free_default','music_free_beam','music_free_slash','music_free_siren','music_free_buzz','music_free_boss','music_free_tini') THEN
    UPDATE public.spectrum_profiles SET music_choice=pg_catalog.substr(p_action,12) WHERE nickname=n;
  ELSIF p_action = 'boss_music_default' THEN
    UPDATE public.spectrum_profiles SET boss_music_alt=false WHERE nickname=n;
  ELSIF p_action = 'boss_music_alt' THEN
    IF NOT p.music_dathir THEN RAISE EXCEPTION 'Track not owned'; END IF;
    UPDATE public.spectrum_profiles SET boss_music_alt=true WHERE nickname=n;
  ELSIF p_action = 'equip' THEN
    IF NOT p.boss_owned THEN RAISE EXCEPTION 'Skin not owned'; END IF;
    UPDATE public.spectrum_profiles SET boss_equipped=true WHERE nickname=n;
  ELSIF p_action = 'default' THEN
    UPDATE public.spectrum_profiles SET boss_equipped=false WHERE nickname=n;
  END IF;
  SELECT * INTO p FROM public.spectrum_profiles WHERE nickname=n;
  RETURN pg_catalog.to_jsonb(p);
END;
$function$;
