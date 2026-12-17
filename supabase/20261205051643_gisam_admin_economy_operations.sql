CREATE OR REPLACE FUNCTION gisam.grant_admin_garden_coins(
  p_user_id text,
  p_amount integer
)
RETURNS jsonb
LANGUAGE plpgsql
SET search_path = gisam, pg_catalog
AS $$
DECLARE
  v_row gisam.garden_economy%ROWTYPE;
BEGIN
  IF p_amount < 1 OR p_amount > 1000000000 THEN
    RAISE EXCEPTION 'Invalid coin grant';
  END IF;

  UPDATE gisam.garden_economy
  SET coins = LEAST(coins::bigint + p_amount::bigint, 1000000000)::integer,
      updated_at = now()
  WHERE user_id = p_user_id
  RETURNING * INTO v_row;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Garden economy profile missing';
  END IF;

  RETURN to_jsonb(v_row);
END;
$$;

REVOKE ALL ON FUNCTION gisam.grant_admin_garden_coins(text, integer) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION gisam.grant_admin_garden_coins(text, integer) TO service_role;
