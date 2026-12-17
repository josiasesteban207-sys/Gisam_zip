import 'package:flutter_test/flutter_test.dart';
import 'package:gisam_app/core/backgrounds.dart';
import 'package:gisam_app/core/services/gisam_economy.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('garden includes all original vector companions with care actions', () {
    final vectorPets = GisamEconomy.pets.where((pet) => pet.isVectorPet).toList();
    expect(vectorPets.map((pet) => pet.id), containsAll(['bunny', 'bird', 'dog', 'dragon', 'snake']));
    expect(GisamEconomy.pets.firstWhere((pet) => pet.id == 'dog').name, 'Kairo');
    expect(GisamEconomy.pets.firstWhere((pet) => pet.id == 'dog').price, 45);
    expect(GisamEconomy.pets.firstWhere((pet) => pet.id == 'dragon').name, 'Drakion');
    expect(GisamEconomy.pets.firstWhere((pet) => pet.id == 'dragon').price, 90);
    expect(GisamEconomy.pets.firstWhere((pet) => pet.id == 'snake').name, 'Sakura');
    expect(GisamEconomy.pets.firstWhere((pet) => pet.id == 'snake').price, 60);
    for (final pet in vectorPets) {
      expect(pet.supportsAnimation(GisamPetAction.idle), isTrue);
      expect(pet.supportsAnimation(GisamPetAction.walk), isTrue);
      expect(pet.supportsAnimation(GisamPetAction.eat), isTrue);
      expect(pet.supportsAnimation(GisamPetAction.play), isTrue);
      expect(pet.sequenceDurationFor(GisamPetAction.walk).inMilliseconds,
          greaterThan(0));
    }
  });

  test('new companions can be adopted, selected and restored per account',
      () async {
    final economy = GisamEconomy();
    await economy.loadForUser('garden-user');
    expect(
        await economy
            .adoptPet(GisamEconomy.pets.firstWhere((p) => p.id == 'bunny')),
        isFalse);
    await economy.completeMiniGame(score: 20, roundId: 'local');
    await economy.completeMiniGame(score: 20, roundId: 'local-2');
    expect(
        await economy
            .adoptPet(GisamEconomy.pets.firstWhere((p) => p.id == 'bunny')),
        isTrue);
    expect(economy.activePet, 'bunny');
    await economy.selectPet(null);
    await economy.selectPet('bunny');
    expect(economy.activePet, 'bunny');

    await economy.completeMiniGame(score: 10, roundId: 'local-3');
    await economy.completeMiniGame(score: 20, roundId: 'local-4');
    await economy.completeMiniGame(score: 20, roundId: 'local-5');
    expect(
        await economy
            .adoptPet(GisamEconomy.pets.firstWhere((p) => p.id == 'bird')),
        isTrue);
    expect(economy.activePet, 'bird');

    await economy.loadForUser('another-user');
    expect(economy.ownedPets, isEmpty);
    expect(economy.activePet, isNull);
    await economy.loadForUser('garden-user');
    expect(economy.ownedPets, containsAll(['bunny', 'bird']));
    expect(economy.activePet, 'bird');
  });

  test('dog, dragon and snake can be purchased and restored', () async {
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

  test('each minigame receives a unique cloud-safe round identifier',
      () async {
    final economy = GisamEconomy();
    final first = await economy.startMiniGame();
    final second = await economy.startMiniGame();

    expect(first, isNot('local'));
    expect(first.length, greaterThanOrEqualTo(8));
    expect(second, isNot(first));
  });

  test('guest minigame coins unlock and select a background', () async {
    final economy = GisamEconomy();
    await economy.loadForUser('guest');

    expect(
      await economy.completeMiniGame(score: 4, roundId: 'local'),
      0,
    );
    expect(
      await economy.completeMiniGame(score: 10, roundId: 'local'),
      15,
    );

    final background = GisamBackgrounds.options[1];
    expect(await economy.buyBackground(background), isFalse);
    for (var attempt = 0; attempt < 6; attempt++) {
      await economy.completeMiniGame(score: 10, roundId: 'local');
    }

    expect(await economy.buyBackground(background), isTrue);
    expect(economy.ownedBackgrounds, contains(background.assetPath));
    expect(economy.coins, 25);

    await economy.selectBackground(background.assetPath);
    expect(economy.activeBackground, background.assetPath);
  });

  test('guest earns more coins for each completed minigame progress bar',
      () async {
    final economy = GisamEconomy();
    await economy.loadForUser('guest');

    expect(await economy.completeMiniGame(score: 10, roundId: 'local'), 15);
    expect(await economy.completeMiniGame(score: 20, roundId: 'local'), 20);
    expect(await economy.completeMiniGame(score: 300, roundId: 'local'), 75);
    expect(economy.coins, 110);
  });

  test('economy state is scoped to the signed-in user', () async {
    final economy = GisamEconomy();
    await economy.loadForUser('user-one');
    await economy.completeMiniGame(score: 10, roundId: 'local');

    await economy.loadForUser('user-two');
    expect(economy.coins, 0);

    await economy.loadForUser('user-one');
    expect(economy.coins, 15);
  });

  test('user actions interrupt spontaneous walks and unsupported actions fail',
      () async {
    final pet = GisamPetOption(
      id: 'test-cat',
      name: 'Michi',
      personality: 'Curioso',
      sprite: 'idle.png',
      idleFrames: const ['idle-1.png', 'idle-2.png'],
      walkFrames: const ['walk-1.png', 'walk-2.png'],
      eatFrames: const ['eat-1.png', 'eat-2.png'],
      sleepFrames: const [],
      playFrames: const [],
      bathFrames: const ['bath-1.png', 'bath-2.png'],
      price: 0,
      idleFrameDuration: const Duration(milliseconds: 5),
      walkFrameDuration: const Duration(milliseconds: 5),
      actionFrameDuration: const Duration(milliseconds: 5),
    );
    final machine = GisamPetStateMachine()..setPet(pet);
    addTearDown(machine.dispose);

    expect(machine.request(GisamPetAction.play), isFalse);
    expect(
      machine.request(
        GisamPetAction.walk,
        priority: GisamPetActionPriority.spontaneous,
        duration: const Duration(milliseconds: 150),
      ),
      isTrue,
    );
    expect(machine.request(GisamPetAction.eat), isTrue);
    expect(machine.currentAction, GisamPetAction.eat);

    await Future<void>.delayed(const Duration(milliseconds: 40));
    expect(machine.currentAction, GisamPetAction.idle);
  });

  test('a second user action waits for the active animation', () async {
    final pet = GisamPetOption(
      id: 'test-cat',
      name: 'Michi',
      personality: 'Curioso',
      sprite: 'idle.png',
      idleFrames: const ['idle-1.png', 'idle-2.png'],
      walkFrames: const ['walk-1.png', 'walk-2.png'],
      eatFrames: const ['eat-1.png', 'eat-2.png'],
      sleepFrames: const [],
      playFrames: const [],
      bathFrames: const ['bath-1.png', 'bath-2.png'],
      price: 0,
      actionFrameDuration: const Duration(milliseconds: 80),
    );
    final machine = GisamPetStateMachine()..setPet(pet);
    addTearDown(machine.dispose);

    machine.request(
      GisamPetAction.eat,
      duration: const Duration(milliseconds: 30),
    );
    expect(machine.request(GisamPetAction.bath), isTrue);
    expect(machine.nextAction, GisamPetAction.bath);
    await Future<void>.delayed(const Duration(milliseconds: 35));
    expect(machine.currentAction, GisamPetAction.bath);
    await Future<void>.delayed(const Duration(milliseconds: 170));
    expect(machine.currentAction, GisamPetAction.idle);
  });
}
