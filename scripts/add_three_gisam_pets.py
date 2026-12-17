from pathlib import Path

root = Path(r"C:\Users\User\Documents\gisi")
econ = root / "mobile/lib/core/services/gisam_economy.dart"
s = econ.read_text(encoding="utf-8-sig")
s = s.replace("bool get isVectorPet => id == 'bunny' || id == 'bird';",
              "bool get isVectorPet => const {'bunny', 'bird', 'dog', 'dragon', 'snake'}.contains(id);")
old = """    GisamPetOption(
      id: 'bird',
      name: 'Pipo',
      personality: 'Alegre y lleno de energía',
      sprite: '',
      idleFrames: const [],
      walkFrames: const [],
      eatFrames: const [],
      sleepFrames: const [],
      playFrames: const [],
      bathFrames: const [],
      price: 50,
    ),
  ]);"""
new = """    GisamPetOption(
      id: 'bird',
      name: 'Pipo',
      personality: 'Alegre y lleno de energía',
      sprite: '',
      idleFrames: const [],
      walkFrames: const [],
      eatFrames: const [],
      sleepFrames: const [],
      playFrames: const [],
      bathFrames: const [],
      price: 50,
    ),
    GisamPetOption(
      id: 'dog',
      name: 'Kairo',
      personality: 'Leal, cariñoso y siempre dispuesto a jugar',
      sprite: '',
      idleFrames: const [],
      walkFrames: const [],
      eatFrames: const [],
      sleepFrames: const [],
      playFrames: const [],
      bathFrames: const [],
      price: 45,
    ),
    GisamPetOption(
      id: 'dragon',
      name: 'Drakion',
      personality: 'Sabio, valiente y protector del jardín',
      sprite: '',
      idleFrames: const [],
      walkFrames: const [],
      eatFrames: const [],
      sleepFrames: const [],
      playFrames: const [],
      bathFrames: const [],
      price: 90,
    ),
    GisamPetOption(
      id: 'snake',
      name: 'Sakura',
      personality: 'Tranquila, curiosa y llena de armonía',
      sprite: '',
      idleFrames: const [],
      walkFrames: const [],
      eatFrames: const [],
      sleepFrames: const [],
      playFrames: const [],
      bathFrames: const [],
      price: 60,
    ),
  ]);"""
if old not in s:
    raise SystemExit("Catalog insertion anchor not found")
s = s.replace(old, new)
econ.write_text(s, encoding="utf-8")

sprite = root / "mobile/lib/core/gisam_pet_sprite.dart"
t = sprite.read_text(encoding="utf-8-sig")
old = """    if (petId == 'bunny') {
      _paintBunny(canvas, phase);
    } else {
      _paintBird(canvas, phase);
    }"""
new = """    switch (petId) {
      case 'bunny':
        _paintBunny(canvas, phase);
      case 'bird':
        _paintBird(canvas, phase);
      case 'dog':
        _paintDog(canvas, phase);
      case 'dragon':
        _paintDragon(canvas, phase);
      case 'snake':
        _paintSnake(canvas, phase);
      default:
        _paintBunny(canvas, phase);
    }"""
if old not in t:
    raise SystemExit("Painter dispatch anchor not found")
t = t.replace(old, new)
marker = """  @override
  bool shouldRepaint(covariant _GardenPetPainter oldDelegate) =>"""
methods = r'''
  void _paintDog(Canvas canvas, double phase) {
    final fur = Paint()..color = const Color(0xFFE9B879);
    final cream = Paint()..color = const Color(0xFFFFE8C9);
    final ear = Paint()..color = const Color(0xFFB87952);
    final ink = Paint()..color = const Color(0xFF51483F);
    final pink = Paint()..color = const Color(0xFFE9A9B7);
    final collar = Paint()..color = const Color(0xFFE58FA8);
    final wag = math.sin(phase * math.pi * 2) * .32;
    canvas.save();
    canvas.translate(78, 65);
    canvas.rotate(wag);
    canvas.drawCircle(const Offset(0, 0), 10, fur);
    canvas.restore();
    canvas.drawOval(const Rect.fromLTWH(25, 52, 52, 34), fur);
    canvas.drawOval(const Rect.fromLTWH(36, 72, 17, 14), cream);
    canvas.drawOval(const Rect.fromLTWH(58, 72, 17, 14), cream);
    canvas.drawOval(const Rect.fromLTWH(20, 25, 18, 31), ear);
    canvas.drawOval(const Rect.fromLTWH(62, 25, 18, 31), ear);
    canvas.drawCircle(const Offset(50, 43), 25, fur);
    canvas.drawOval(const Rect.fromLTWH(34, 46, 32, 22), cream);
    canvas.drawCircle(const Offset(42, 40), 2.8, ink);
    canvas.drawCircle(const Offset(58, 40), 2.8, ink);
    canvas.drawCircle(const Offset(50, 51), 4, ink);
    canvas.drawCircle(const Offset(34, 51), 4, pink);
    canvas.drawCircle(const Offset(66, 51), 4, pink);
    canvas.drawRRect(RRect.fromRectAndRadius(
      const Rect.fromLTWH(36, 66, 28, 7), const Radius.circular(4)), collar);
    canvas.drawCircle(const Offset(50, 73), 3, Paint()..color = const Color(0xFFFFD477));
  }

  void _paintDragon(Canvas canvas, double phase) {
    final scale = Paint()..color = const Color(0xFF75B8D4);
    final body = Paint()..color = const Color(0xFFB9E5F0);
    final belly = Paint()..color = const Color(0xFFEAF8F6);
    final spike = Paint()..color = const Color(0xFF4E91B9);
    final ink = Paint()..color = const Color(0xFF34566A);
    final wing = Paint()..color = const Color(0xFF8ED0E2).withValues(alpha: .9);
    final flap = math.sin(phase * math.pi * 2) * .10;
    final leftWing = Path()
      ..moveTo(39, 54)..quadraticBezierTo(5, 20, 14, 67)
      ..quadraticBezierTo(25, 75, 42, 70)..close();
    final rightWing = Path()
      ..moveTo(61, 54)..quadraticBezierTo(95, 20, 86, 67)
      ..quadraticBezierTo(75, 75, 58, 70)..close();
    canvas.save();
    canvas.translate(50, 55);
    canvas.rotate(-flap);
    canvas.translate(-50, -55);
    canvas.drawPath(leftWing, wing);
    canvas.drawPath(rightWing, wing);
    canvas.restore();
    canvas.drawOval(const Rect.fromLTWH(25, 53, 50, 31), body);
    canvas.drawOval(const Rect.fromLTWH(38, 66, 28, 15), belly);
    canvas.drawCircle(const Offset(50, 39), 23, body);
    final horns = Path()
      ..moveTo(34, 24)..lineTo(28, 8)..lineTo(43, 20)..close()
      ..moveTo(58, 20)..lineTo(73, 8)..lineTo(66, 27)..close();
    canvas.drawPath(horns, spike);
    for (var i = 0; i < 4; i++) {
      final x = 38.0 + i * 8;
      final p = Path()
        ..moveTo(x, 55)..lineTo(x + 4, 45)..lineTo(x + 8, 55)..close();
      canvas.drawPath(p, scale);
    }
    canvas.drawCircle(const Offset(42, 38), 2.7, ink);
    canvas.drawCircle(const Offset(58, 38), 2.7, ink);
    canvas.drawOval(const Rect.fromLTWH(44, 47, 12, 7), belly);
    canvas.drawCircle(const Offset(50, 50), 2, ink);
    canvas.drawCircle(const Offset(35, 48), 4, Paint()..color = const Color(0xFFF2B6BD));
    canvas.drawCircle(const Offset(65, 48), 4, Paint()..color = const Color(0xFFF2B6BD));
    canvas.drawOval(const Rect.fromLTWH(20, 76, 17, 10), body);
    canvas.drawOval(const Rect.fromLTWH(63, 76, 17, 10), body);
  }

  void _paintSnake(Canvas canvas, double phase) {
    final body = Paint()..color = const Color(0xFFB88BD6);
    final light = Paint()..color = const Color(0xFFE8C8EE);
    final pink = Paint()..color = const Color(0xFFE9A9B7);
    final ink = Paint()..color = const Color(0xFF51483F);
    final flower = Paint()..color = const Color(0xFFFFD477);
    final path = Path()
      ..moveTo(18, 79)
      ..cubicTo(5, 61, 29, 48, 45, 67)
      ..cubicTo(61, 88, 86, 76, 76, 58)
      ..cubicTo(70, 47, 55, 52, 56, 39);
    final snakeStroke = Paint()
      ..color = const Color(0xFFB88BD6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 17
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(path, snakeStroke);
    final bellyStroke = Paint()
      ..color = const Color(0xFFE8C8EE)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(path, bellyStroke);
    canvas.drawCircle(const Offset(56, 34), 15, body);
    canvas.drawCircle(const Offset(50, 32), 2.1, ink);
    canvas.drawCircle(const Offset(62, 32), 2.1, ink);
    canvas.drawCircle(const Offset(56, 40), 2.2, pink);
    canvas.drawLine(const Offset(56, 42), const Offset(56, 48),
      Paint()..color = pink.color..strokeWidth = 1.8..strokeCap = StrokeCap.round);
    for (var i = 0; i < 5; i++) {
      final a = (i * math.pi * 2 / 5) + phase * .08;
      canvas.drawCircle(Offset(70 + math.cos(a) * 5, 17 + math.sin(a) * 5), 3.1, pink);
    }
    canvas.drawCircle(const Offset(70, 17), 2.4, flower);
  }

'''
if marker not in t:
    raise SystemExit("Painter method anchor not found")
t = t.replace(marker, methods + marker)
sprite.write_text(t, encoding="utf-8")

backend = root / "backend/services/supabase_gisam_store.py"
b = backend.read_text(encoding="utf-8-sig")
b = b.replace('PET_PRICES = {"cat": 0, "bunny": 35, "bird": 50}',
              'PET_PRICES = {"cat": 0, "bunny": 35, "bird": 50, "dog": 45, "dragon": 90, "snake": 60}')
backend.write_text(b, encoding="utf-8")

migration = root / "supabase/20261210_gisam_add_companion_pets.sql"
migration.write_text("""-- Add three original vector companions to the GISAM pet catalog.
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
""", encoding="utf-8")
print("Updated Flutter catalog, vector painter, trusted API catalog, and created Supabase migration.")
