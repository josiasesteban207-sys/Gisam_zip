from pathlib import Path
root=Path(r"C:\Users\User\Documents\gisi\mobile\test\core")
p=root/"gisam_pet_sprite_test.dart"
s=p.read_text(encoding="utf-8-sig")
s=s.replace("Nube and Pipo render as original vector companions", "All vector companions render as original garden pets")
p.write_text(s,encoding="utf-8")

p=root/"services/gisam_economy_test.dart"
s=p.read_text(encoding="utf-8-sig")
s=s.replace("garden includes two original vector companions with care actions", "garden includes all original vector companions with care actions")
old="""    final bunny = GisamEconomy.pets.firstWhere((pet) => pet.id == 'bunny');
    final bird = GisamEconomy.pets.firstWhere((pet) => pet.id == 'bird');

    expect(bunny.name, 'Nube');
    expect(bird.name, 'Pipo');
    expect(bunny.isVectorPet, isTrue);
    expect(bird.isVectorPet, isTrue);
    for (final pet in [bunny, bird]) {"""
new="""    final vectorPets = GisamEconomy.pets.where((pet) => pet.isVectorPet).toList();
    expect(vectorPets.map((pet) => pet.id), containsAll(['bunny', 'bird', 'dog', 'dragon', 'snake']));
    expect(GisamEconomy.pets.firstWhere((pet) => pet.id == 'dog').name, 'Kairo');
    expect(GisamEconomy.pets.firstWhere((pet) => pet.id == 'dog').price, 45);
    expect(GisamEconomy.pets.firstWhere((pet) => pet.id == 'dragon').name, 'Drakion');
    expect(GisamEconomy.pets.firstWhere((pet) => pet.id == 'dragon').price, 90);
    expect(GisamEconomy.pets.firstWhere((pet) => pet.id == 'snake').name, 'Sakura');
    expect(GisamEconomy.pets.firstWhere((pet) => pet.id == 'snake').price, 60);
    for (final pet in vectorPets) {"""
if old not in s:
    raise SystemExit("economy test anchor not found")
s=s.replace(old,new)
anchor="""  test('each minigame receives a unique cloud-safe round identifier',"""
extra="""  test('dog, dragon and snake can be purchased and restored', () async {
    final economy = GisamEconomy();
    await economy.loadForUser('new-pets-user');
    for (var i = 0; i < 12; i++) {
      await economy.completeMiniGame(score: 20, roundId: 'pets-round-$i');
    }
    for (final id in ['dog', 'dragon', 'snake']) {
      final pet = GisamEconomy.pets.firstWhere((item) => item.id == id);
      expect(await economy.adoptPet(pet), isTrue);
      expect(economy.ownedPets, contains(id));
      expect(economy.activePet, id);
    }
    await economy.loadForUser('new-pets-user');
    expect(economy.ownedPets, containsAll(['dog', 'dragon', 'snake']));
    expect(economy.activePet, 'snake');
    economy.dispose();
  });

"""
s=s.replace(anchor,extra+anchor)
p.write_text(s,encoding="utf-8")
print("updated pet tests")
