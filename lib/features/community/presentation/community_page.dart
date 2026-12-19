import 'package:go_router/go_router.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../data/community_repository.dart';
import 'community_search_controller.dart';
import 'public_profile_avatar.dart';

class CommunityPage extends StatefulWidget {
  const CommunityPage({required this.repository, super.key});
  final CommunityRepository repository;
  @override
  State<CommunityPage> createState() => _CommunityPageState();
}

class _CommunityPageState extends State<CommunityPage> {
  late CommunitySearchController _controller;
  final _text = TextEditingController();
  @override
  void initState() {
    super.initState();
    _bind();
  }

  void _bind() {
    _controller = CommunitySearchController(widget.repository)
      ..addListener(_changed);
  }

  void _changed() {
    if (!mounted) return;
    if (_controller.query.isEmpty && _text.text.isNotEmpty) _text.clear();
    setState(() {});
  }

  @override
  void didUpdateWidget(covariant CommunityPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.repository != oldWidget.repository) {
      _controller.dispose();
      _text.clear();
      _bind();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _text.dispose();
    super.dispose();
  }

  Future<void> _open(String id) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await context.push(AppRoutes.publicProfile(id));
    if (mounted) _controller.changeQuery(_text.text);
  }

  Widget _counter(String label) => Expanded(
    child: Column(
      children: [
        const Text(
          '—',
          style: TextStyle(fontSize: 36, fontWeight: FontWeight.w800),
        ),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13),
        ),
      ],
    ),
  );

  Widget _profileCard(PublicProfile profile) => Padding(
    key: ValueKey('public-user-${profile.id}'),
    padding: const EdgeInsets.fromLTRB(13, 24, 13, 0),
    child: Stack(
      alignment: Alignment.topCenter,
      children: [
        Container(
          margin: const EdgeInsets.only(top: 28),
          padding: const EdgeInsets.fromLTRB(20, 43, 20, 16),
          decoration: BoxDecoration(
            color: const Color(0xFF2D2D2D),
            border: Border.all(color: const Color(0xFF4A4A4A)),
          ),
          child: Column(
            children: [
              Text(
                profile.name,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.accent,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 2.21,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  _counter('odbytych podróży'),
                  const SizedBox(
                    height: 54,
                    child: VerticalDivider(color: Color(0xFF767676)),
                  ),
                  _counter('odwiedzonych krajów'),
                ],
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => _open(profile.id),
                child: const Text('ZOBACZ PROFIL'),
              ),
            ],
          ),
        ),
        PublicProfileAvatar(
          profile: profile,
          baseUri: Uri.parse(widget.repository.dio.options.baseUrl),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => ListView(
    key: const ValueKey('community-page'),
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    padding: const EdgeInsets.fromLTRB(28, 32, 28, 28),
    children: [
      const Text(
        'Społeczność Firefly',
        textAlign: TextAlign.center,
        style: TextStyle(
          color: AppColors.accent,
          fontWeight: FontWeight.w800,
          letterSpacing: 3,
        ),
      ),
      const SizedBox(height: 12),
      const Text(
        'Zobacz, dokąd podróżują inni użytkownicy.',
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 32),
      const Text(
        'Szukaj użytkownika po nazwie',
        textAlign: TextAlign.center,
        style: TextStyle(fontWeight: FontWeight.w900),
      ),
      const SizedBox(height: 12),
      TextField(
        key: const ValueKey('community-query'),
        controller: _text,
        maxLength: 100,
        style: const TextStyle(color: Colors.white, fontSize: 15),
        onChanged: _controller.changeQuery,
        textInputAction: TextInputAction.search,
        onSubmitted: (_) => _controller.load(),
        decoration: InputDecoration(
          hintText: 'Nazwa użytkownika',
          hintStyle: const TextStyle(
            color: Color(0xFF767676),
            fontStyle: FontStyle.italic,
          ),
          counterText: '',
          filled: true,
          fillColor: const Color(0xFF2D2D2D),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 12,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(11),
            borderSide: const BorderSide(color: Color(0xFF4A4A4A), width: 1.5),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(11),
            borderSide: const BorderSide(color: AppColors.accent, width: 1.5),
          ),
          suffixIcon: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_text.text.isNotEmpty)
                IconButton(
                  tooltip: 'Wyczyść wyszukiwanie',
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    _text.clear();
                    _controller.changeQuery('');
                  },
                ),
              IconButton(
                tooltip: 'Szukaj użytkownika',
                onPressed: () => _controller.load(),
                icon: SvgPicture.asset(
                  'assets/icons/community_search.svg',
                  width: 21,
                  height: 21,
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 20),
      if (_controller.query.trim().length < 2)
        const Text(
          'Wpisz co najmniej 2 znaki. Widzisz tu tylko profile publiczne.',
          textAlign: TextAlign.center,
        ),
      if (_controller.loading)
        const Center(
          child: CircularProgressIndicator(key: ValueKey('community-loading')),
        ),
      if (_controller.error != null) ...[
        Text(
          _controller.error!,
          key: const ValueKey('community-error'),
          textAlign: TextAlign.center,
        ),
        TextButton(
          onPressed: () => _controller.load(more: _controller.items.isNotEmpty),
          child: const Text('Spróbuj ponownie'),
        ),
      ],
      if (!_controller.loading &&
          _controller.error == null &&
          _controller.query.trim().length >= 2 &&
          _controller.items.isEmpty)
        const Text(
          'Nie znaleziono publicznych profili.',
          key: ValueKey('community-empty'),
          textAlign: TextAlign.center,
        ),
      for (final profile in _controller.items) _profileCard(profile),
      if (_controller.hasMore)
        Padding(
          padding: const EdgeInsets.only(top: 20),
          child: OutlinedButton(
            key: const ValueKey('community-more'),
            onPressed: _controller.loading
                ? null
                : () => _controller.load(more: true),
            child: const Text('WIĘCEJ PROFILI'),
          ),
        ),
      const SizedBox(height: 28),
      const Text(
        'Chcesz, żeby inni mogli zobaczyć Twój profil?',
        textAlign: TextAlign.center,
      ),
      TextButton(
        onPressed: () => context.push(AppRoutes.profile),
        child: const Text('Ustawienia widoczności profilu'),
      ),
    ],
  );
}
