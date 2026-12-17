-- Add three original vector companions to the GISAM pet catalog.
-- Prices match the Flutter shop and the trusted API catalog.
CREATE OR REPLACE FUNCTION gisam.apply_garden_action(
  p_user_id text,
  p_action text,
  p_payload jsonb DEFAULT '{}'::jsonb
)
RETURNS jsonb
LANGUAGE plpgsql
SET search_path = gisam, pg_catalog
AS $$
DECLARE
  v_row gisam.garden_economy%ROWTYPE;
  v_success boolean := true;
  v_reward integer := 0;
  v_path text;
  v_pet text;
  v_price integer;
  v_score integer;
  v_round_id text;
  v_inserted integer;
  v_today date := (now() AT TIME ZONE 'America/Guayaquil')::date;
BEGIN
  SELECT * INTO v_row
  FROM gisam.garden_economy
  WHERE user_id = p_user_id
  FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Garden economy profile missing'; END IF;

  IF p_action = 'claim_daily' THEN
    IF v_row.last_daily_claim IS DISTINCT FROM v_today THEN
      v_row.login_streak := CASE WHEN v_row.last_daily_claim = v_today - 1 THEN v_row.login_streak + 1 ELSE 1 END;
      v_reward := 15 + LEAST(GREATEST(v_row.login_streak - 1, 0), 6) * 5;
      v_row.coins := v_row.coins + v_reward;
      v_row.last_daily_claim := v_today;
    ELSE v_success := false; END IF;

  ELSIF p_action = 'care' THEN
    CASE p_payload->>'care_action'
      WHEN 'feed' THEN
        IF v_row.coins < 5 THEN RAISE EXCEPTION 'INSUFFICIENT_COINS'; END IF;
        v_row.coins := v_row.coins - 5;
        v_row.pet_hunger := LEAST(100, v_row.pet_hunger + 25);
      WHEN 'play' THEN v_row.pet_affection := LEAST(100, v_row.pet_affection + 15);
      WHEN 'bath' THEN
        v_row.pet_hunger := GREATEST(0, v_row.pet_hunger - 3);
        v_row.pet_affection := LEAST(100, v_row.pet_affection + 8);
      ELSE RAISE EXCEPTION 'Invalid pet care action';
    END CASE;

  ELSIF p_action = 'buy_background' THEN
    v_path := p_payload->>'asset_path';
    v_price := CASE v_path
      WHEN 'assets/themes/theme 1.jpg' THEN 0 WHEN 'assets/themes/theme 2.jpg' THEN 80
      WHEN 'assets/themes/theme 3.jpg' THEN 100 WHEN 'assets/themes/theme 4.jpg' THEN 120
      WHEN 'assets/themes/theme 5.jpg' THEN 150 WHEN 'assets/themes/theme 6.jpg' THEN 180
      WHEN 'assets/themes/Theme 7.jpg' THEN 220 WHEN 'assets/themes/Theme 8.jpg' THEN 250
      ELSE NULL END;
    IF v_price IS NULL THEN RAISE EXCEPTION 'Unknown background'; END IF;
    IF v_path = ANY(v_row.owned_backgrounds) THEN v_success := false;
    ELSIF v_row.coins < v_price AND NOT v_row.admin_free_purchases THEN v_success := false;
    ELSE
      IF NOT v_row.admin_free_purchases THEN v_row.coins := v_row.coins - v_price; END IF;
      v_row.owned_backgrounds := array_append(v_row.owned_backgrounds, v_path);
    END IF;

  ELSIF p_action = 'adopt_pet' THEN
    v_pet := p_payload->>'pet_id';
    v_price := CASE v_pet
      WHEN 'cat' THEN 0 WHEN 'bunny' THEN 35 WHEN 'bird' THEN 50
      WHEN 'dog' THEN 45 WHEN 'dragon' THEN 90 WHEN 'snake' THEN 60
      ELSE NULL END;
    IF v_price IS NULL THEN RAISE EXCEPTION 'Unknown pet'; END IF;
    IF v_pet = ANY(v_row.owned_pets) THEN v_row.active_pet := v_pet; v_success := false;
    ELSIF v_row.coins < v_price AND NOT v_row.admin_free_purchases THEN v_success := false;
    ELSE
      IF NOT v_row.admin_free_purchases THEN v_row.coins := v_row.coins - v_price; END IF;
      v_row.owned_pets := array_append(v_row.owned_pets, v_pet);
      v_row.active_pet := v_pet;
    END IF;

  ELSIF p_action = 'select_background' THEN
    v_path := p_payload->>'asset_path';
    IF NOT (v_path = ANY(v_row.owned_backgrounds)) THEN RAISE EXCEPTION 'Background not owned'; END IF;
    v_row.active_background := v_path;

  ELSIF p_action = 'select_pet' THEN
    v_pet := NULLIF(p_payload->>'pet_id', '');
    IF v_pet IS NOT NULL AND NOT (v_pet = ANY(v_row.owned_pets)) THEN RAISE EXCEPTION 'Pet not owned'; END IF;
    v_row.active_pet := v_pet;

  ELSIF p_action = 'complete_minigame' THEN
    v_round_id := p_payload->>'round_id';
    v_score := (p_payload->>'score')::integer;
    IF v_round_id IS NULL OR length(v_round_id) < 8 OR length(v_round_id) > 128 OR v_score < 0 OR v_score > 100 THEN
      RAISE EXCEPTION 'Invalid mini game result';
    END IF;
    INSERT INTO gisam.garden_economy_events(user_id, idempotency_key, action)
    VALUES (p_user_id, 'minigame:' || v_round_id, p_action)
    ON CONFLICT (user_id, idempotency_key) DO NOTHING;
    GET DIAGNOSTICS v_inserted = ROW_COUNT;
    IF v_inserted = 0 THEN v_success := false;
    ELSE
      v_reward := CASE WHEN v_score < 5 THEN 0 WHEN v_score < 10 THEN 8
        ELSE LEAST(75, 15 + GREATEST((v_score / 10) - 1, 0) * 5) END;
      v_row.coins := v_row.coins + v_reward;
    END IF;
  ELSE RAISE EXCEPTION 'Unsupported garden action';
  END IF;

  UPDATE gisam.garden_economy
  SET coins = v_row.coins, login_streak = v_row.login_streak,
      pet_hunger = v_row.pet_hunger, pet_affection = v_row.pet_affection,
      last_daily_claim = v_row.last_daily_claim, owned_backgrounds = v_row.owned_backgrounds,
      owned_pets = v_row.owned_pets, active_background = v_row.active_background,
      active_pet = v_row.active_pet, updated_at = now()
  WHERE user_id = p_user_id RETURNING * INTO v_row;

  RETURN jsonb_build_object('success', v_success, 'reward', v_reward, 'economy', to_jsonb(v_row));
END;
$$;

REVOKE ALL ON FUNCTION gisam.apply_garden_action(text, text, jsonb) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION gisam.apply_garden_action(text, text, jsonb) TO service_role;
