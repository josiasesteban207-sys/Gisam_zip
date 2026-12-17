import 'package:flutter/material.dart';
import '../../core/backgrounds.dart';
import '../../core/theme.dart';
import '../../core/gisam_controller.dart';
import '../../core/services/gisam_account_service.dart';
import '../../core/services/gisam_economy.dart';
import '../activities/activities_page.dart';
import '../admin/admin_panel_page.dart';
import '../chatbot/chatbot_page.dart';
import '../community/community_page.dart';
import '../friends/friends_page.dart';
import '../game/game_page.dart';
import '../home/home_page.dart';
import '../missions/missions_page.dart';
import '../music/music_page.dart';
import '../pets/pets_page.dart';
import '../profile/profile_page.dart';
import '../settings/settings_page.dart';
import '../store/store_page.dart';

class GisamShell extends StatefulWidget {
  final GisamController controller;
  final GisamEconomy economy;
  final GisamAccount? account;
  final String? accountError;
  final Future<GisamAccount> Function() onSignIn;
  final Future<void> Function() onSignOut;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;
  final String backgroundAsset;
  const GisamShell(
      {super.key,
      required this.controller,
      required this.economy,
      required this.account,
      required this.accountError,
      required this.onSignIn,
      required this.onSignOut,
      required this.themeMode,
      required this.onThemeModeChanged,
      required this.backgroundAsset});

  @override
  State<GisamShell> createState() => _GisamShellState();
}

class _GisamShellState extends State<GisamShell> {
  int index = 0;
  List<Widget> get pages => [
        HomePage(
            controller: widget.controller,
            economy: widget.economy,
            displayName: widget.account?.displayName),
        PetsPage(economy: widget.economy),
        ActivitiesPage(controller: widget.controller),
        ProfilePage(
            controller: widget.controller,
            economy: widget.economy,
            account: widget.account,
            onSignIn: widget.onSignIn,
            onSignOut: widget.onSignOut),
      ];

  void _openPage(Widget page) {
    Navigator.pop(context);
    Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => GisamBackground(
                assetPath: widget.backgroundAsset, child: page)));
  }

  void _openChat({bool closeDrawer = false}) {
    if (closeDrawer) Navigator.pop(context);
    Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => GisamBackground(
                  assetPath: widget.backgroundAsset,
                  child: Material(
                      color: Colors.transparent,
                      child: Scaffold(
                          backgroundColor: Colors.transparent,
                          body: ChatbotPage(
                              controller: widget.controller,
                              onSignIn: () async {
                                await widget.onSignIn();
                              }))),
                )));
  }

  @override
  Widget build(BuildContext context) {
    if (widget.controller.loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final colors = Theme.of(context).colorScheme;
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    final pageWidgets = pages;
    final pageTransitionDuration =
        reduceMotion ? Duration.zero : const Duration(milliseconds: 240);
    return GisamBackground(
      assetPath: widget.backgroundAsset,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: index == 0
            ? null
            : AppBar(
                automaticallyImplyLeading: false,
                backgroundColor: Colors.transparent,
                surfaceTintColor: Colors.transparent,
                elevation: 0,
                toolbarHeight: 48,
                leading: Builder(
                    builder: (context) => IconButton(
                          tooltip: 'Abrir menú',
                          onPressed: () => Scaffold.of(context).openDrawer(),
                          icon: const Icon(Icons.menu_rounded,
                              color: GisamTheme.forest, size: 27),
                        )),
                title: Text(
                    const ['', 'Animales', 'Actividades', 'Mi perfil'][index],
                    style: const TextStyle(
                        color: GisamTheme.forest,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.2,
                        fontSize: 17)),
                actions: [
                  IconButton(
                      tooltip: 'Hablar con GISAM',
                      onPressed: _openChat,
                      icon: const Icon(Icons.smart_toy_rounded,
                          color: GisamTheme.pinkAccent, size: 25)),
                  const SizedBox(width: 5),
                ],
              ),
        drawer: Drawer(
          backgroundColor: GisamTheme.cream,
          child: SafeArea(
              child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
              child: Row(
                children: [
                  Container(
                    width: 76,
                    height: 76,
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: GisamTheme.warmBorder),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x14000000),
                          blurRadius: 10,
                          offset: Offset(0, 3),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(15),
                      child: Image.asset(
                        'assets/themes/inicio/Logo-inicia.png',
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const Icon(
                          Icons.spa_rounded,
                          color: Color(0xFFD9799D),
                          size: 38,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'GISAM',
                          style: TextStyle(
                            color: GisamTheme.forest,
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.1,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          widget.account?.displayName ?? 'Mi jardín',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: GisamTheme.forest,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          widget.account?.email ?? 'Tu espacio para florecer',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: GisamTheme.mutedText,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(color: GisamTheme.warmBorder),
            Expanded(
                child: ListView(padding: EdgeInsets.zero, children: [
              _DrawerItem(
                  icon: Icons.home_rounded,
                  label: 'Inicio',
                  onTap: () {
                    Navigator.pop(context);
                    setState(() => index = 0);
                  }),
              _DrawerItem(
                  icon: Icons.pets_rounded,
                  label: 'Animales',
                  onTap: () {
                    Navigator.pop(context);
                    setState(() => index = 1);
                  }),
              _DrawerItem(
                  icon: Icons.self_improvement_rounded,
                  label: 'Actividades',
                  onTap: () {
                    Navigator.pop(context);
                    setState(() => index = 2);
                  }),
              _DrawerItem(
                  icon: Icons.person_rounded,
                  label: 'Mi perfil',
                  onTap: () {
                    Navigator.pop(context);
                    setState(() => index = 3);
                  }),
              if (widget.account?.isAdmin == true)
                _DrawerItem(
                    icon: Icons.admin_panel_settings_rounded,
                    label: 'Administración',
                    onTap: () => _openPage(AdminPanelPage(
                        account: widget.account!,
                        economy: widget.economy,
                        controller: widget.controller))),
              const Padding(
                  padding: EdgeInsets.fromLTRB(20, 16, 20, 7),
                  child: Text('TU JARDÍN',
                      style: TextStyle(
                          color: Color(0xFF897D75),
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1))),
              _DrawerItem(
                  icon: Icons.flag_rounded,
                  label: 'Misiones',
                  onTap: () =>
                      _openPage(MissionsPage(controller: widget.controller))),
              _DrawerItem(
                  icon: Icons.storefront_rounded,
                  label: 'Tienda',
                  onTap: () => _openPage(StorePage(
                      economy: widget.economy,
                      onOpenPets: () =>
                          _openPage(PetsPage(economy: widget.economy))))),
              _DrawerItem(
                  icon: Icons.sports_esports_rounded,
                  label: 'Videojuego',
                  onTap: () => _openPage(GamePage(
                      economy: widget.economy, controller: widget.controller))),
              _DrawerItem(
                  icon: Icons.people_rounded,
                  label: 'Amigos',
                  onTap: () => _openPage(FriendsPage(
                      controller: widget.controller,
                      onSignIn: () async {
                        await widget.onSignIn();
                      }))),
              _DrawerItem(
                  icon: Icons.music_note_rounded,
                  label: 'Música',
                  onTap: () => _openPage(MusicPage(
                      controller: widget.controller,
                      accountId: widget.account?.uid))),
              _DrawerItem(
                  icon: Icons.forum_rounded,
                  label: 'Comunidad',
                  onTap: () => _openPage(CommunityPage(
                      key: ValueKey(widget.account?.uid ?? 'guest'),
                      accountId: widget.account?.uid))),
              const Padding(
                  padding: EdgeInsets.fromLTRB(20, 16, 20, 7),
                  child: Text('APLICACIÓN',
                      style: TextStyle(
                          color: Color(0xFF897D75),
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1))),
              _DrawerItem(
                  icon: Icons.smart_toy_rounded,
                  label: 'Asistente GISAM',
                  onTap: () => _openChat(closeDrawer: true)),
              _DrawerItem(
                  icon: Icons.settings_rounded,
                  label: 'Ajustes',
                  onTap: () => _openPage(SettingsPage(
                      themeMode: widget.themeMode,
                      onThemeModeChanged: widget.onThemeModeChanged,
                      backgroundAsset: widget.backgroundAsset,
                      onOpenStore: () => _openPage(StorePage(
                          economy: widget.economy,
                          onOpenPets: () =>
                              _openPage(PetsPage(economy: widget.economy))))))),
            ])),
            if (widget.accountError != null)
              Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text('Cuenta: ${widget.accountError}',
                      style: TextStyle(color: colors.error, fontSize: 11))),
          ])),
        ),
        body: IndexedStack(
          index: index,
          children: [
            for (var pageIndex = 0; pageIndex < pageWidgets.length; pageIndex++)
              AnimatedSlide(
                offset:
                    index == pageIndex ? Offset.zero : const Offset(0, .012),
                duration: pageTransitionDuration,
                curve: Curves.easeOutCubic,
                child: AnimatedOpacity(
                  opacity: index == pageIndex ? 1 : 0,
                  duration: pageTransitionDuration,
                  curve: Curves.easeOutCubic,
                  child: IgnorePointer(
                    ignoring: index != pageIndex,
                    child: ExcludeSemantics(
                      excluding: index != pageIndex,
                      child: pageWidgets[pageIndex],
                    ),
                  ),
                ),
              ),
          ],
        ),
        floatingActionButton: index == 1
            ? null
            : FloatingActionButton(
                heroTag: 'gisam_assistant_fab',
                elevation: 4,
                backgroundColor: GisamTheme.forest,
                foregroundColor: Colors.white,
                tooltip: 'Hablar con GISAM',
                onPressed: _openChat,
                child: const Icon(Icons.auto_awesome_rounded),
              ),
        bottomNavigationBar: NavigationBar(
          height: 76,
          backgroundColor: GisamTheme.creamSurface,
          indicatorColor: const Color(0xFFE7EFE3),
          selectedIndex: index,
          onDestinationSelected: (value) => setState(() => index = value),
          destinations: const [
            NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home_rounded),
                label: 'Inicio'),
            NavigationDestination(
                icon: Icon(Icons.pets_outlined),
                selectedIcon: Icon(Icons.pets_rounded),
                label: 'Animales'),
            NavigationDestination(
                icon: Icon(Icons.auto_awesome_outlined),
                selectedIcon: Icon(Icons.auto_awesome_rounded),
                label: 'Actividades'),
            NavigationDestination(
                icon: Icon(Icons.person_outline_rounded),
                selectedIcon: Icon(Icons.person_rounded),
                label: 'Perfil'),
          ],
        ),
      ),
    );
  }
}

class _DrawerItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _DrawerItem(
      {required this.icon, required this.label, required this.onTap});
  @override
  Widget build(BuildContext context) => ListTile(
        dense: true,
        leading: Icon(icon, color: GisamTheme.sage),
        title: Text(label,
            style: const TextStyle(
                color: GisamTheme.forest, fontWeight: FontWeight.w600)),
        trailing: const Icon(Icons.chevron_right_rounded,
            color: Color(0xFFB6A58E), size: 19),
        onTap: onTap,
      );
}
