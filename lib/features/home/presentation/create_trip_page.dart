import 'package:dio/dio.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../auth/data/auth_repository.dart';
import '../../auth/presentation/auth_widgets.dart';
import '../data/trip_draft.dart';
import '../data/trip_details.dart';
import '../data/trip_repository.dart';
import '../data/trip_route.dart';
import 'trip_stages_controller.dart';
import 'trip_stages_editor.dart';

class CreateTripPage extends StatefulWidget {
  const CreateTripPage({
    required this.repository,
    this.initialDraft,
    this.editingTrip,
    super.key,
  });
  final TripRepository repository;
  final TripDraft? initialDraft;
  final TripDetails? editingTrip;

  @override
  State<CreateTripPage> createState() => _CreateTripPageState();
}

class _CreateTripPageState extends State<CreateTripPage> {
  final _form = GlobalKey<FormState>();
  final _dates = GlobalKey<FormFieldState<DateTimeRange>>();
  final _firstField = GlobalKey();
  final _errorAnchor = GlobalKey();
  final _cancel = CancelToken();
  bool get _editing => widget.editingTrip != null;
  late final _initialDraft = widget.editingTrip == null
      ? widget.initialDraft
      : TripDraft.fromDetails(widget.editingTrip!);
  late final _title = TextEditingController(text: _initialDraft?.title);
  late final _description = TextEditingController(
    text: _initialDraft?.description,
  );
  late final TripStagesController _stages;
  int _step = 0;
  DateTime? _startDate, _endDate;
  DateTimeRange? get _range =>
      _startDate != null && _endDate != null && !_endDate!.isBefore(_startDate!)
      ? DateTimeRange(start: _startDate!, end: _endDate!)
      : null;
  bool _saving = false, _saved = false, _picking = false;
  String? _error;
  bool get _locked => _saving || _saved || _picking;

  @override
  void initState() {
    super.initState();
    _stages = TripStagesController(
      widget.repository,
      initialStops: _initialDraft?.stops ?? [],
      allowEmpty: _editing,
    );
    _stages.addListener(_stagesChanged);
    _startDate = _initialDraft?.startDate;
    _endDate = _initialDraft?.endDate;
  }

  void _stagesChanged() {
    if (mounted) setState(() => _error = null);
  }

  @override
  void dispose() {
    _cancel.cancel();
    _stages.removeListener(_stagesChanged);
    _stages.dispose();
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  TripDraft get _draft => TripDraft(
    title: _title.text,
    description: _description.text,
    startDate: _startDate,
    endDate: _endDate,
    stops: _stages.stops,
  );

  void _leave({bool changed = false}) {
    if (context.canPop()) {
      context.pop(changed);
    } else {
      context.go(AppRoutes.home);
    }
  }

  void _reveal(GlobalKey key) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final target = key.currentContext;
        if (mounted && target != null) {
          Scrollable.ensureVisible(
            target,
            alignment: 0.5,
            duration: const Duration(milliseconds: 200),
          );
        }
      });

  Future<void> _submit() async {
    if (_locked) return;
    FocusScope.of(context).unfocus();
    if (_step == 0) {
      if (!_form.currentState!.validate()) {
        _reveal(_firstField);
        return;
      }
      setState(() {
        _step = 1;
        _error = null;
      });
      await _stages.loadModes();
      return;
    }
    final validation = TripStopDraft.validate(
      _stages.stops,
      allowEmpty: _editing,
    );
    if (validation != null ||
        (_stages.stops.isNotEmpty && _stages.preview == null)) {
      setState(
        () => _error = validation ?? 'Oblicz trasę przed zapisaniem podróży.',
      );
      return;
    }
    final draft = _draft;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (_editing) {
        await widget.repository.update(
          widget.editingTrip!.id,
          draft,
          cancelToken: _cancel,
        );
      } else {
        await widget.repository.create(draft, cancelToken: _cancel);
      }
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saved = true;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _leave(changed: true);
      });
    } on AuthFailure catch (failure) {
      if (mounted) {
        setState(() => _error = failure.message);
        _reveal(_errorAnchor);
      }
    } finally {
      if (mounted && !_saved) setState(() => _saving = false);
    }
  }

  Future<void> _pickDates(BuildContext localizedContext) async {
    if (_locked) return;
    FocusScope.of(context).unfocus();
    setState(() => _picking = true);
    try {
      final range = await showDateRangePicker(
        context: localizedContext,
        locale: const Locale('pl'),
        firstDate: DateTime(1),
        lastDate: DateTime(9999, 12, 31),
        initialDateRange: _range,
        helpText: 'Daty podróży',
        saveText: 'ZATWIERDŹ',
        confirmText: 'ZATWIERDŹ',
        cancelText: 'ANULUJ',
        fieldStartLabelText: 'Data rozpoczęcia',
        fieldEndLabelText: 'Data zakończenia',
        switchToInputEntryModeIcon: const Icon(
          Icons.edit_calendar,
          key: ValueKey('trip-date-input-mode'),
        ),
        switchToCalendarEntryModeIcon: const Icon(
          Icons.calendar_month,
          key: ValueKey('trip-date-calendar-mode'),
        ),
      );
      if (mounted && range != null) {
        setState(() {
          _startDate = range.start;
          _endDate = range.end;
        });
        _dates.currentState?.didChange(range);
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  String _date(DateTime? date, String empty) => date == null
      ? empty
      : '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year.toString().padLeft(4, '0')}';

  Widget _dateBox(BuildContext localizedContext, {required bool start}) =>
      Semantics(
        label: start ? 'Data rozpoczęcia' : 'Data zakończenia',
        child: TextButton(
          key: ValueKey(start ? 'create-trip-start' : 'create-trip-end'),
          onPressed: _locked ? null : () => _pickDates(localizedContext),
          style: TextButton.styleFrom(
            backgroundColor: const Color(0xFF2D2D2D),
            foregroundColor: AppColors.text,
            side: const BorderSide(color: Color(0xFF4A4A4A), width: 1.5),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(11),
            ),
            minimumSize: const Size(48, 36),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            textStyle: const TextStyle(
              fontFamily: 'Figtree',
              fontSize: 15,
              height: 1.2,
            ),
          ),
          child: Text(start ? _date(_startDate, 'Od') : _date(_endDate, 'Do')),
        ),
      );

  Widget _dateField(BuildContext localizedContext) => FormField<DateTimeRange>(
    key: _dates,
    initialValue: _range,
    validator: (_) => _draft.validateDates(allowMissing: _editing),
    builder: (field) => Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _editing ? 'data (opcjonalnie)' : 'data',
            style: const TextStyle(height: 1.2),
          ),
          const SizedBox(height: 4),
          LayoutBuilder(
            builder: (context, constraints) {
              final calendar = IconButton(
                key: const ValueKey('create-trip-calendar'),
                tooltip: 'Wybierz zakres dat',
                onPressed: _locked ? null : () => _pickDates(localizedContext),
                icon: SvgPicture.asset(
                  'assets/trips/calendar.svg',
                  width: 27,
                  height: 27,
                ),
              );
              if (constraints.maxWidth < 280 ||
                  MediaQuery.textScalerOf(context).scale(15) > 20) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _dateBox(localizedContext, start: true),
                    const SizedBox(height: 4),
                    _dateBox(localizedContext, start: false),
                    Align(alignment: Alignment.centerRight, child: calendar),
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: _dateBox(localizedContext, start: true)),
                  const SizedBox(
                    width: 19,
                    child: Text('–', textAlign: TextAlign.center),
                  ),
                  Expanded(child: _dateBox(localizedContext, start: false)),
                  SizedBox(width: 41, child: calendar),
                ],
              );
            },
          ),
          if (_editing && (_startDate != null || _endDate != null))
            TextButton(
              key: const ValueKey('edit-trip-clear-dates'),
              onPressed: _locked
                  ? null
                  : () {
                      setState(() {
                        _startDate = null;
                        _endDate = null;
                      });
                      _dates.currentState?.didChange(null);
                    },
              child: const Text('Wyczyść daty'),
            ),
          if (field.errorText != null)
            Semantics(
              liveRegion: true,
              child: Text(
                field.errorText!,
                key: const ValueKey('create-trip-date-error'),
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  fontSize: 12,
                ),
              ),
            ),
        ],
      ),
    ),
  );

  Widget _world() => SizedBox(
    height: 348 + MediaQuery.viewPaddingOf(context).top,
    child: ClipRect(
      child: LayoutBuilder(
        builder: (context, constraints) => ColoredBox(
          color: AppColors.black,
          child: Stack(
            children: [
              Positioned(
                top: -89 + MediaQuery.viewPaddingOf(context).top,
                left: (constraints.maxWidth - 393) / 2 - 191,
                width: 861.471,
                height: 568.662,
                child: ExcludeSemantics(
                  child: SvgPicture.asset('assets/trips/world.svg'),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving && !_picking && _step == 0,
    onPopInvokedWithResult: (didPop, result) {
      if (!didPop && !_locked && _step == 1) setState(() => _step = 0);
    },
    child: Scaffold(
      key: ValueKey(_editing ? 'edit-trip-page' : 'create-trip-page'),
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        toolbarHeight: 62,
        leadingWidth: 60,
        leading: IconButton(
          key: const ValueKey('create-trip-back'),
          tooltip: 'Wstecz',
          onPressed: _locked
              ? null
              : () {
                  if (_step == 1) {
                    setState(() {
                      _step = 0;
                      _error = null;
                    });
                  } else {
                    _leave();
                  }
                },
          icon: RotatedBox(
            quarterTurns: 2,
            child: SvgPicture.asset(
              'assets/trips/back.svg',
              width: 22,
              height: 14.7279,
            ),
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: IconButton(
              tooltip: _editing ? 'O edycji podróży' : 'O tworzeniu podróży',
              onPressed: _locked
                  ? null
                  : () => showDialog<void>(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: Text(
                          _editing ? 'Edycja podróży' : 'Nowa podróż',
                        ),
                        content: Text(
                          _editing
                              ? 'Zmień dane podróży, punkty i transport. Przelicz trasę przed zapisem. Możesz zachować brak dat i brak punktów. Anulowanie nie zapisuje zmian.'
                              : 'Podaj nazwę, daty i opcjonalny opis, a następnie dodaj co najmniej dwa punkty z podpowiedzi i transport dla każdego odcinka. Oblicz trasę przed zapisem. Dane pozostają zachowane przy cofaniu między krokami.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text('ROZUMIEM'),
                          ),
                        ],
                      ),
                    ),
              icon: SizedBox.square(
                dimension: 28,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SvgPicture.asset(
                      'assets/dashboard/help.svg',
                      width: 28,
                      height: 28,
                    ),
                    const Text(
                      '?',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF353535),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          Positioned(top: 0, left: 0, right: 0, child: _world()),
          Padding(
            padding: EdgeInsets.only(
              top: 62 + MediaQuery.viewPaddingOf(context).top,
            ),
            child: Localizations.override(
              context: context,
              locale: const Locale('pl'),
              delegates: GlobalMaterialLocalizations.delegates,
              child: Builder(
                builder: (localizedContext) => SingleChildScrollView(
                  key: const ValueKey('create-trip-scroll'),
                  child: Column(
                    children: [
                      const SizedBox(height: 252),
                      Container(
                        width: double.infinity,
                        decoration: const BoxDecoration(
                          color: AppColors.background,
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(34),
                          ),
                        ),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 480),
                            child: Padding(
                              padding: EdgeInsets.fromLTRB(
                                _step == 0 ? 52 : 28,
                                20,
                                _step == 0 ? 51 : 28,
                                30,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (_editing)
                                    const Padding(
                                      padding: EdgeInsets.only(bottom: 12),
                                      child: Text(
                                        'Edycja podróży',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          color: AppColors.accent,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  Text(
                                    'Krok ${_step + 1} z 2',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.inactive,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  if (_step == 0)
                                    Form(
                                      key: _form,
                                      autovalidateMode:
                                          AutovalidateMode.onUserInteraction,
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          const Text(
                                            'Gdzie tym razem zaświeci się światło?',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontFamily: 'Caveat',
                                              fontWeight: FontWeight.w700,
                                              fontSize: 15,
                                              height: 1,
                                              color: Color(0xFF5D5D5D),
                                            ),
                                          ),
                                          const SizedBox(height: 30),
                                          Semantics(
                                            header: true,
                                            label: 'Nowa podróż',
                                            child: const Text(
                                              'podstawowe informacje',
                                              textAlign: TextAlign.center,
                                              style: TextStyle(
                                                color: AppColors.accent,
                                                fontSize: 15,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 24),
                                          if (_saving)
                                            const LinearProgressIndicator(
                                              semanticsLabel:
                                                  'Zapisywanie podróży',
                                            ),
                                          KeyedSubtree(
                                            key: _firstField,
                                            child: AuthField(
                                              fieldKey: 'create-trip-title',
                                              label: 'nazwa podróży',
                                              controller: _title,
                                              enabled: !_locked,
                                              validator:
                                                  TripDraft.validateTitle,
                                              outlined: true,
                                              fillColor: const Color(
                                                0xFF2D2D2D,
                                              ),
                                            ),
                                          ),
                                          _dateField(localizedContext),
                                          AuthField(
                                            fieldKey: 'create-trip-description',
                                            label: 'opis (opcjonalnie)',
                                            labelWidget: const Text.rich(
                                              TextSpan(
                                                children: [
                                                  TextSpan(text: 'opis '),
                                                  TextSpan(
                                                    text: '(opcjonalnie)',
                                                    style: TextStyle(
                                                      color: Color(0xFF707070),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            controller: _description,
                                            enabled: !_locked,
                                            validator:
                                                TripDraft.validateDescription,
                                            outlined: true,
                                            maxLines: 5,
                                            keyboardType:
                                                TextInputType.multiline,
                                            maxLength:
                                                TripDraft.descriptionLimit,
                                            fillColor: const Color(0xFF2D2D2D),
                                          ),
                                          if (_error != null)
                                            Padding(
                                              key: _errorAnchor,
                                              padding: const EdgeInsets.only(
                                                top: 12,
                                              ),
                                              child: Semantics(
                                                liveRegion: true,
                                                child: Text(
                                                  _error!,
                                                  key: const ValueKey(
                                                    'create-trip-error',
                                                  ),
                                                  style: TextStyle(
                                                    color: Theme.of(context)
                                                        .colorScheme
                                                        .error,
                                                  ),
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    )
                                  else ...[
                                    TripStagesEditor(
                                      controller: _stages,
                                      locked: _locked,
                                    ),
                                    if (_error != null)
                                      Padding(
                                        key: _errorAnchor,
                                        padding: const EdgeInsets.only(top: 12),
                                        child: Text(
                                          _error!,
                                          key: const ValueKey(
                                            'create-trip-error',
                                          ),
                                          style: TextStyle(
                                            color: Theme.of(context)
                                                .colorScheme
                                                .error,
                                          ),
                                        ),
                                      ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: ColoredBox(
        color: AppColors.navigation,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(36, 18, 55, 20),
            child: Row(
              children: [
                SizedBox(
                  width: 110,
                  child: TextButton(
                    key: const ValueKey('create-trip-cancel'),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.text,
                      textStyle: const TextStyle(
                        fontFamily: 'Figtree',
                        fontSize: 16,
                        height: 1,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onPressed: _locked ? null : () => _leave(),
                    child: const Text('ANULUJ'),
                  ),
                ),
                const Spacer(),
                SizedBox(
                  width: 110,
                  child: FilledButton(
                    key: const ValueKey('create-trip-save'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(110, 35),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      textStyle: const TextStyle(
                        fontFamily: 'Figtree',
                        fontSize: 16,
                        height: 1,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    onPressed: _locked ? null : _submit,
                    child: _saving
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              semanticsLabel: 'Zapisywanie podróży',
                              color: AppColors.background,
                            ),
                          )
                        : Text(_step == 0 ? 'DALEJ' : 'ZAPISZ'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
