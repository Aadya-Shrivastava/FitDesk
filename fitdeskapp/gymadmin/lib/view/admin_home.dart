import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import 'package:gymadmin/Model/adminmodel.dart';
import 'package:gymadmin/Model/ownermodel.dart';
import 'package:gymadmin/controller/admincontroller.dart';
import 'package:gymadmin/theme/app_palette.dart';
import 'package:gymadmin/view/wallet.dart';
import 'package:gymadmin/widgets/mode_shell.dart';
import 'package:gymadmin/widgets/routes/page_constants.dart';
import 'package:gymadmin/widgets/screen_kit.dart';
import 'package:gymadmin/widgets/state_views.dart';
import 'package:gymadmin/widgets/ui_kit.dart';

/// Home of FitDesk's own staff.
class AdminHomeView extends StatelessWidget {
  AdminHomeView({super.key});

  final c = Get.put(AdminGymsController());

  @override
  Widget build(BuildContext context) => ModeHome(
        title: 'FitDesk admin',
        role: 'Super admin',
        onResume: c.gyms.load,
        menu: const [
          (Icons.account_balance_wallet_outlined, 'WhatsApp wallets', RouteName.adminGyms),
          (Icons.tune_rounded, 'WhatsApp number and price', RouteName.adminWhatsapp),
          (Icons.campaign_outlined, 'Send notifications', RouteName.broadcasts),
          (Icons.notifications_none_rounded, 'Notifications', RouteName.notifications),
          (Icons.person_outline_rounded, 'Profile', RouteName.profile),
        ],
        body: LoaderBody<List<GymWallet>>(
          loader: c.gyms,
          children: (gyms) {
            final waiting = gyms.where((g) => g.waiting).toList();
            return [
              TwoColumns([
                CountTile(
                    value: '${waiting.length}',
                    label: 'Waiting',
                    icon: Icons.hourglass_top_rounded,
                    color: waiting.isEmpty ? AppPalette.success : AppPalette.warning,
                    onTap: () => Get.toNamed(RouteName.adminGyms)),
                CountTile(
                    value: '${gyms.where((g) => g.enabled).length} / ${gyms.length}',
                    label: 'WhatsApp on',
                    icon: Icons.chat_outlined,
                    color: AppPalette.secondary,
                    onTap: () => Get.toNamed(RouteName.adminGyms)),
              ]),
              if (waiting.isNotEmpty) ...[
                const SizedBox(height: 14),
                const SectionHeader('Paid, still off'),
                for (final g in waiting)
                  Padding(padding: const EdgeInsets.only(bottom: 10), child: GymCard(g, c: c)),
              ],
              const SizedBox(height: 14),
              const SectionHeader('Manage'),
              LinkTile(
                  icon: Icons.account_balance_wallet_outlined,
                  title: 'WhatsApp wallets',
                  subtitle: 'All gyms, balances and statements',
                  onTap: () => Get.toNamed(RouteName.adminGyms)),
              const SizedBox(height: 10),
              LinkTile(
                  icon: Icons.tune_rounded,
                  title: 'WhatsApp number and price',
                  onTap: () => Get.toNamed(RouteName.adminWhatsapp)),
              const SizedBox(height: 10),
              LinkTile(
                  icon: Icons.campaign_outlined,
                  title: 'Send notifications',
                  subtitle: 'To everyone, one gym or some people',
                  onTap: () => Get.toNamed(RouteName.broadcasts)),
            ];
          },
        ),
      );
}

/// Asks, then turns WhatsApp on or off for a gym.
Future<void> toggleGym(BuildContext context, AdminGymsController c, GymWallet g) async {
  final on = !g.enabled;
  final sure = await askConfirm(context,
      title: '${on ? 'Turn on' : 'Turn off'} WhatsApp?',
      content: Text(on
          ? '${g.name} can send WhatsApp messages from its balance of ${fmtMoney(g.balance)}.'
          : '${g.name} will not send WhatsApp messages any more. The balance stays.'),
      yes: on ? 'Turn on' : 'Turn off',
      danger: !on);
  if (!sure) return;
  final problem = await c.toggle(g.id, on);
  say(problem == null ? g.name : 'Could not change it',
      problem ?? 'WhatsApp is ${on ? 'on' : 'off'} now.');
}

class GymCard extends StatelessWidget {
  final GymWallet g;
  final AdminGymsController c;
  const GymCard(this.g, {super.key, required this.c});

  @override
  Widget build(BuildContext context) => AppCard(
        onTap: () => Get.toNamed(RouteName.adminGym, arguments: g),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(g.name, style: appText(15, weight: FontWeight.w600)),
                Text('Balance ${fmtMoney(g.balance)}',
                    style: appText(12.5, color: AppPalette.textSecondary)),
              ]),
            ),
            GymChip(g),
          ]),
          if (g.waiting) ...[
            const SizedBox(height: 12),
            BusyButton(label: 'Turn on', onPressed: () => toggleGym(context, c, g)),
          ],
        ]),
      );
}

class GymChip extends StatelessWidget {
  final GymWallet g;
  const GymChip(this.g, {super.key});

  @override
  Widget build(BuildContext context) => g.waiting
      ? StatusChip(label: 'Waiting', color: AppPalette.warning)
      : g.enabled
          ? StatusChip(label: 'On', color: AppPalette.success)
          : StatusChip(label: 'Off', color: AppPalette.textSecondary);
}

class AdminGymsView extends StatefulWidget {
  const AdminGymsView({super.key});

  @override
  State<AdminGymsView> createState() => _AdminGymsViewState();
}

class _AdminGymsViewState extends State<AdminGymsView> {
  final c = Get.find<AdminGymsController>()..gyms.load();
  String _search = '';

  bool _matches(GymWallet g) => '${g.name} ${g.email ?? ''} ${g.phone ?? ''}'
      .toLowerCase()
      .contains(_search.toLowerCase());

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppPalette.background,
        appBar: simpleAppBar('WhatsApp wallets'),
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: SearchField(
                hint: 'Search by gym, email or phone',
                onSearch: (q) => setState(() => _search = q)),
          ),
          Expanded(
            child: LoaderBody<List<GymWallet>>(
              // The search is not reactive, so rebuild for every new text.
              key: ValueKey(_search),
              loader: c.gyms,
              isEmpty: (gyms) => !gyms.any(_matches),
              empty: () => EmptyView(
                  icon: Icons.store_outlined,
                  title: 'No gyms found',
                  subtitle: 'Try another search.',
                  onRefresh: c.gyms.load),
              children: (gyms) => [
                for (final g in gyms.where(_matches))
                  Padding(padding: const EdgeInsets.only(bottom: 10), child: GymCard(g, c: c)),
              ],
            ),
          ),
        ]),
      );
}

/// One gym: on/off, money and its statement.
class AdminGymView extends StatefulWidget {
  final GymWallet gym;
  const AdminGymView({super.key, required this.gym});

  @override
  State<AdminGymView> createState() => _AdminGymViewState();
}

class _AdminGymViewState extends State<AdminGymView> {
  final c = Get.find<AdminGymsController>();
  late final statement = gymStatement(widget.gym.id)..reload();

  Future<void> _adjust(GymWallet g) async {
    if (await showAppSheet<bool>(context, _AdjustSheet(c: c, g: g)) == true) statement.reload();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppPalette.background,
        appBar: simpleAppBar(widget.gym.name),
        body: PagedBody<WalletEntry>(
          loader: statement,
          emptyIcon: Icons.receipt_long_outlined,
          emptyTitle: 'No entries yet',
          emptyText: 'Recharges and sent messages will show up here.',
          row: WalletEntryCard.new,
          header: Obx(() {
            c.gyms.data.value; // rebuild when the gym changes
            return _head(c.byId(widget.gym.id) ?? widget.gym);
          }),
        ),
      );

  Widget _head(GymWallet g) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AppCard(
          gradient: AppPalette.headerGradient,
          padding: const EdgeInsets.all(20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                  child: Text('Balance', style: appText(12.5, color: AppPalette.textSecondary))),
              GymChip(g),
            ]),
            FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(fmtMoney(g.balance), style: appText(34, weight: FontWeight.w700))),
            InfoLine('Recharged', fmtMoney(g.recharged)),
            InfoLine('Used', fmtMoney(g.used)),
            if (g.email != null) InfoLine('Email', g.email!),
            if (g.phone != null) InfoLine('Phone', g.phone!),
          ]),
        ),
        const SizedBox(height: 12),
        BusyButton(
            label: g.enabled ? 'Turn off WhatsApp' : 'Turn on WhatsApp',
            onPressed: () => toggleGym(context, c, g)),
        const SizedBox(height: 10),
        BusyButton(
            label: 'Add or remove money',
            icon: Icons.currency_rupee_rounded,
            onPressed: () => _adjust(g)),
        const SizedBox(height: 12),
        ContactButtons(g.phone),
        const SizedBox(height: 24),
        const SectionHeader('Statement'),
      ]);
}

class _AdjustSheet extends StatefulWidget {
  final AdminGymsController c;
  final GymWallet g;
  const _AdjustSheet({required this.c, required this.g});

  @override
  State<_AdjustSheet> createState() => _AdjustSheetState();
}

class _AdjustSheetState extends State<_AdjustSheet> {
  final _form = GlobalKey<FormState>();
  final _amount = TextEditingController(), _note = TextEditingController();
  bool _add = true;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _error = null);
    if (!_form.currentState!.validate()) return;
    final typed = num.parse(_amount.text.trim());
    final amount = _add ? typed : -typed, after = widget.g.balance + amount;
    final sure = await askConfirm(context,
        title: _add ? 'Add money?' : 'Remove money?',
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          InfoLine('Gym', widget.g.name),
          InfoLine(_add ? 'Add' : 'Remove', fmtMoney(typed)),
          InfoLine('New balance', fmtMoney(after),
              color: after < 0 ? AppPalette.error : AppPalette.success),
        ]),
        yes: _add ? 'Add' : 'Remove',
        danger: !_add);
    if (!sure) return;
    final problem = await widget.c.adjust(widget.g.id, amount, _note.text.trim());
    if (!mounted) return;
    problem == null ? Navigator.pop(context, true) : setState(() => _error = problem);
  }

  @override
  Widget build(BuildContext context) => Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.g.name, style: appText(18, weight: FontWeight.w700)),
          Text('Balance now ${fmtMoney(widget.g.balance)}',
              style: appText(12.5, color: AppPalette.textSecondary)),
          const SizedBox(height: 10),
          Wrap(spacing: 8, children: [
            PickChip(label: 'Add money', selected: _add, onTap: () => setState(() => _add = true)),
            PickChip(
                label: 'Remove money', selected: !_add, onTap: () => setState(() => _add = false)),
          ]),
          const SizedBox(height: 14),
          FormBox('Amount', _amount,
              suffix: '₹',
              keyboard: const TextInputType.numberWithOptions(decimal: true),
              formatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d{0,7}\.?\d{0,2}'))],
              check: (t) => (num.tryParse(t) ?? 0) > 0 ? null : 'Enter an amount'),
          FormBox('Note', _note, hint: 'Paid by cash', maxLength: 190, check: mustFill),
          ErrorLine(_error),
          BusyButton(label: 'Next', onPressed: _save),
        ]),
      );
}

/// The WhatsApp number that sends for every gym, and the price.
class AdminWhatsappView extends StatefulWidget {
  const AdminWhatsappView({super.key});

  @override
  State<AdminWhatsappView> createState() => _AdminWhatsappViewState();
}

class _AdminWhatsappViewState extends State<AdminWhatsappView> {
  final c = WhatsappSettingsController();
  final _form = GlobalKey<FormState>();
  final _number = TextEditingController(),
      _token = TextEditingController(),
      _language = TextEditingController(),
      _price = TextEditingController(),
      _min = TextEditingController(),
      _testPhone = TextEditingController();
  String? _error, _testError;

  @override
  void initState() {
    super.initState();
    ever(c.settings.data, (s) {
      if (s == null || !mounted) return;
      String number(double v) => v % 1 == 0 ? '${v.toInt()}' : '$v';
      _number.text = s.phoneNumberId;
      _language.text = s.language;
      _price.text = number(s.price);
      _min.text = number(s.minRecharge);
      _token.clear();
    });
    c.settings.load();
  }

  @override
  void dispose() {
    for (final t in [_number, _token, _language, _price, _min, _testPhone]) {
      t.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _error = null);
    if (!_form.currentState!.validate()) return;
    final problem = await c.save(
        phoneNumberId: _number.text.trim(),
        token: _token.text.trim(),
        language: _language.text.trim(),
        price: double.parse(_price.text.trim()),
        minRecharge: double.parse(_min.text.trim()));
    if (!mounted) return;
    setState(() => _error = problem);
    if (problem == null) say('Saved', 'The new settings are in use.');
  }

  Future<void> _test() async {
    final phone = tenDigits(_testPhone.text);
    setState(() => _testError = phone == null ? 'Enter a 10-digit phone number.' : null);
    if (phone == null) return;
    final problem = await c.test(phone);
    if (!mounted) return;
    setState(() => _testError = problem);
    if (problem == null) say('Sent', 'Look for the test message on $phone.');
  }

  static final _money = [FilteringTextInputFormatter.allow(RegExp(r'^\d{0,6}\.?\d{0,2}'))];
  static String? _amount(String t) => (double.tryParse(t) ?? 0) > 0 ? null : 'Enter an amount';

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppPalette.background,
        appBar: simpleAppBar('WhatsApp number and price'),
        body: Form(
          key: _form,
          child: LoaderBody<WhatsappSettings>(
            loader: c.settings,
            children: (s) => [
              Row(children: [
                Expanded(
                    child: Text('Messages of all gyms are sent from this number.',
                        style: appText(13, color: AppPalette.textSecondary))),
                const SizedBox(width: 10),
                StatusChip(
                    label: s.ready ? 'Ready' : 'Not ready',
                    color: s.ready ? AppPalette.success : AppPalette.warning),
              ]),
              const SizedBox(height: 18),
              FormBox('Phone number ID', _number,
                  keyboard: TextInputType.number, check: mustFill),
              FormBox('Access token', _token,
                  obscure: true,
                  hint: s.tokenSaved ? 'Saved' : null,
                  helper: s.tokenSaved ? 'Saved. Fill this in only to replace it.' : null,
                  check: (t) => t.isEmpty && !s.tokenSaved ? 'Fill this in' : null),
              FormBox('Language', _language, hint: 'en', check: mustFill),
              FormBox('Price per message', _price,
                  suffix: '₹',
                  keyboard: const TextInputType.numberWithOptions(decimal: true),
                  formatters: _money,
                  check: _amount),
              FormBox('Smallest recharge', _min,
                  suffix: '₹',
                  keyboard: const TextInputType.numberWithOptions(decimal: true),
                  formatters: _money,
                  check: _amount),
              ErrorLine(_error),
              BusyButton(label: 'Save', onPressed: _save),
              const SizedBox(height: 30),
              const SectionHeader('Free test message'),
              FormBox('Phone', _testPhone,
                  keyboard: TextInputType.phone,
                  formatters: [FilteringTextInputFormatter.allow(RegExp(r'[\d+\s-]'))]),
              ErrorLine(_testError),
              BusyButton(label: 'Send test', icon: Icons.send_rounded, onPressed: _test),
            ],
          ),
        ),
      );
}
