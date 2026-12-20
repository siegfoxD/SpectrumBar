-- SpectrumBar V0.3.26 migration. Run in Supabase SQL Editor once.
-- Existing profiles, credits, skins, rewards and match rows are retained.
BEGIN;
ALTER TABLE public.spectrum_profiles
  ADD COLUMN IF NOT EXISTS music_chariot boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS music_dathir boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS music_choice text NOT NULL DEFAULT '',
  ADD COLUMN IF NOT EXISTS boss_music_alt boolean NOT NULL DEFAULT false;
ALTER TABLE public.spectrum_profiles DROP CONSTRAINT IF EXISTS spectrum_music_choice_check;
ALTER TABLE public.spectrum_profiles ADD CONSTRAINT spectrum_music_choice_check CHECK (
  music_choice='' OR (music_choice='chariot' AND music_chariot) OR (music_choice='dathir' AND music_dathir)
);
ALTER TABLE public.spectrum_profiles DROP CONSTRAINT IF EXISTS spectrum_boss_music_check;
ALTER TABLE public.spectrum_profiles ADD CONSTRAINT spectrum_boss_music_check CHECK (NOT boss_music_alt OR music_dathir);
-- Expand the original fighter ID checks. No row deletion.
ALTER TABLE public.spectrum_matches
  DROP CONSTRAINT IF EXISTS spectrum_matches_fighter_1_check,
  DROP CONSTRAINT IF EXISTS spectrum_matches_fighter_2_check;
ALTER TABLE public.spectrum_matches
  ADD CONSTRAINT spectrum_matches_fighter_1_check CHECK(fighter_1 BETWEEN 0 AND 7),
  ADD CONSTRAINT spectrum_matches_fighter_2_check CHECK(fighter_2 BETWEEN 0 AND 7);
CREATE OR REPLACE FUNCTION public.get_spectrum_stats(p_version text)
RETURNS TABLE(fighter_id integer,usage_rate numeric,win_rate numeric)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
 WITH appearances AS (
  SELECT fighter_1 AS fighter, CASE WHEN winner=0 THEN 1 ELSE 0 END AS won
  FROM public.spectrum_matches WHERE game_version=p_version
  UNION ALL
  SELECT fighter_2, CASE WHEN winner=1 THEN 1 ELSE 0 END
  FROM public.spectrum_matches WHERE game_version=p_version AND mode='duo'
 ), totals AS (
  SELECT fighter,count(*) AS games,sum(won) AS wins FROM appearances GROUP BY fighter
 )
 SELECT ids.id,round(100.0*coalesce(t.games,0)/nullif((SELECT count(*) FROM appearances),0),2),
  round(100.0*t.wins/nullif(t.games,0),2)
 FROM generate_series(0,7) AS ids(id) LEFT JOIN totals t ON t.fighter=ids.id ORDER BY ids.id;
$$;
REVOKE ALL ON FUNCTION public.get_spectrum_stats(text) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.get_spectrum_stats(text) TO anon,authenticated;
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
  IF p_action IS NULL OR p_action NOT IN ('open', 'reward', 'buy', 'equip', 'default', 'buy_chariot', 'buy_dathir', 'music_chariot', 'music_dathir', 'music_auto', 'boss_music_default', 'boss_music_alt') THEN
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
  ELSIF p_action = 'music_chariot' THEN
    IF NOT p.music_chariot THEN RAISE EXCEPTION 'Track not owned'; END IF;
    UPDATE public.spectrum_profiles SET music_choice='chariot' WHERE nickname=n;
  ELSIF p_action = 'music_dathir' THEN
    IF NOT p.music_dathir THEN RAISE EXCEPTION 'Track not owned'; END IF;
    UPDATE public.spectrum_profiles SET music_choice='dathir' WHERE nickname=n;
  ELSIF p_action = 'music_auto' THEN
    UPDATE public.spectrum_profiles SET music_choice='' WHERE nickname=n;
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
$$;
REVOKE ALL ON FUNCTION public.spectrum_profile(text,text,uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.spectrum_profile(text,text,uuid) TO anon, authenticated;
COMMIT;
