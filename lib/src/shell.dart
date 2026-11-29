import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'brand.dart';
import 'crm_store.dart';
import 'models.dart';
import 'pages/consignment_page.dart';
import 'pages/contacts_page.dart';
import 'pages/dashboard_page.dart';
import 'pages/deals_page.dart';
import 'pages/reports_page.dart';
import 'pages/tasks_page.dart';
import 'theme.dart';
import 'widgets/common.dart';
import 'widgets/forms.dart';
import 'widgets/prospect_dialogs.dart';
import 'format.dart';
import 'pages/products_page.dart';
import 'widgets/data_tools.dart';
import 'widgets/consignment_forms.dart';
import 'widgets/import_dialog.dart';

class _Destination {
  const _Destination(this.label, this.shortLabel, this.icon);
  final String label;
  final String shortLabel;
  final IconData icon;
}

const _destinations = [
  _Destination('Overview', 'Overview', Icons.grid_view_rounded),
  _Destination('Dealers', 'Dealers', Icons.storefront_outlined),
  _Destination('Deals', 'Deals', Icons.trending_up_rounded),
  _Destination('Consignment', 'Depot', Icons.pedal_bike_rounded),
  _Destination('Tasks', 'Tasks', Icons.check_circle_outline_rounded),
  _Destination('Reports', 'Reports', Icons.bar_chart_rounded),
];

class CrmShell extends StatefulWidget {
  const CrmShell({super.key, this.onFirstOpen});

  final Future<void> Function(BuildContext context)? onFirstOpen;

  @override
  State<CrmShell> createState() => _CrmShellState();
}

/// Dev aid: `--dart-define=START_PAGE=2` opens a specific page on launch.
const _startPage = int.fromEnvironment('START_PAGE');

class _CrmShellState extends State<CrmShell> {
  int _page = _startPage.clamp(0, _destinations.length - 1);
  String _query = '';
  ContactStatus? _status;
  ShopType? _type;
  DealerSort _sort = DealerSort.newest;

  /// What the Dealers page shows.
  ContactsView _view = ContactsView.dealers;
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    final first = widget.onFirstOpen;
    if (first != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) first(context);
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _selectPage(int index) {
    setState(() => _page = index);
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
  }

  void _onQueryChanged(String value) {
    setState(() {
      _query = value;
      // Search is about contacts: jump there from pages that don't show them.
      if (value.isNotEmpty && _page > 1) _page = 1;
    });
  }

  Future<void> _addContact() async {
    final contact = await showContactForm(context);
    if (contact == null || !mounted) return;
    setState(() {
      _view = ContactsView.dealers;
      _status = null;
      _type = null;
      _query = '';
      _searchController.clear();
      _page = 1;
    });
    showMessage(context, '${contact.name} was added to your dealers.');
  }

  Future<void> _addPrivateCustomer() async {
    final customer = await showContactForm(context, kind: ContactKind.person);
    if (customer == null || !mounted) return;
    setState(() {
      _status = null;
      _query = '';
      _searchController.clear();
      _view = ContactsView.private;
      _page = 1;
    });
    showMessage(context, '${customer.name} was added as a private customer.');
  }

  Future<void> _addProspect() async {
    final prospect = await showProspectForm(context);
    if (prospect == null || !mounted) return;
    setState(() {
      _query = '';
      _searchController.clear();
      _view = ContactsView.prospects;
      _page = 1;
    });
    showMessage(context, '${prospect.name} was added to your prospects.');
  }

  Future<void> _importContacts() async {
    final imported = await importContactsFromCsv(context);
    if (!imported || !mounted) return;
    setState(() {
      _status = null;
      _type = null;
      _query = '';
      _searchController.clear();
    });
    _selectPage(1);
  }

  /// The quick "add" action in the mobile top bar depends on the page.
  void _quickAdd() {
    switch (_page) {
      case 2:
        showDealForm(context);
      case 3:
        showBikeForm(context);
      case 4:
        showTaskForm(context);
      case 1 when _view == ContactsView.private:
        _addPrivateCustomer();
      case 1 when _view == ContactsView.prospects:
        _addProspect();
      default:
        _addContact();
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = CrmScope.of(context);
    final filter = ContactFilter(
      query: _query,
      status: _status,
      onStatusChanged: (s) => setState(() => _status = s),
      type: _type,
      onTypeChanged: (t) => setState(() => _type = t),
      sort: _sort,
      onSortChanged: (s) => setState(() => _sort = s),
    );
    final contacts = filter.apply(
      store.contacts,
      lastContact: store.lastContactAt,
    );
    final listed = _view == ContactsView.private
        ? filter.apply(store.privateCustomers, lastContact: store.lastContactAt)
        : contacts;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 1000;
        final isMobile = constraints.maxWidth < 680;
        final page = switch (_page) {
          1 => ContactsPage(
            contacts: listed,
            filter: filter,
            view: _view,
            onViewChanged: (v) => setState(() {
              _view = v;
              _status = null;
            }),
            onAddContact: switch (_view) {
              ContactsView.prospects => _addProspect,
              ContactsView.dealers => _addContact,
              ContactsView.private => _addPrivateCustomer,
            },
            onImport: _importContacts,
          ),
          2 => const DealsPage(),
          3 => const ConsignmentPage(),
          4 => const TasksPage(),
          5 => const ReportsPage(),
          _ => DashboardPage(
            isMobile: isMobile,
            contacts: contacts,
            filter: filter,
            onPageSelect: _selectPage,
            onAddContact: _addContact,
          ),
        };
        return AnnotatedRegion<SystemUiOverlayStyle>(
          // White status bar icons over the black shell bar.
          value: SystemUiOverlayStyle.light,
          child: Scaffold(
            body: Column(
              children: [
                _ShellBar(
                  title: _destinations[_page].label,
                  isMobile: isMobile,
                  searchController: _searchController,
                  onQueryChanged: _onQueryChanged,
                  onOpenTasks: () => _selectPage(4),
                  onQuickAdd: _quickAdd,
                  onImport: _importContacts,
                ),
                Expanded(
                  child: Row(
                    // Full height, so a short page starts at the top.
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (isDesktop)
                        _SideNavigation(selected: _page, onSelect: _selectPage),
                      Expanded(
                        child: SafeArea(
                          top: false,
                          child: SingleChildScrollView(
                            controller: _scrollController,
                            padding: EdgeInsets.fromLTRB(
                              isMobile ? 16 : 32,
                              24,
                              isMobile ? 16 : 32,
                              36,
                            ),
                            child: page,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            bottomNavigationBar: isDesktop
                ? null
                : NavigationBar(
                    height: 66,
                    selectedIndex: _page,
                    onDestinationSelected: _selectPage,
                    labelBehavior:
                        NavigationDestinationLabelBehavior.onlyShowSelected,
                    destinations: [
                      for (final d in _destinations)
                        NavigationDestination(
                          icon: Icon(d.icon),
                          label: d.shortLabel,
                        ),
                    ],
                  ),
          ),
        );
      },
    );
  }
}

/// The black bar across the top (Fiori's shell bar): logo, page title,
/// search, today's tasks and the account menu.
class _ShellBar extends StatelessWidget {
  const _ShellBar({
    required this.title,
    required this.isMobile,
    required this.searchController,
    required this.onQueryChanged,
    required this.onOpenTasks,
    required this.onQuickAdd,
    required this.onImport,
  });

  final String title;
  final bool isMobile;
  final TextEditingController searchController;
  final ValueChanged<String> onQueryChanged;
  final VoidCallback onOpenTasks;
  final VoidCallback onQuickAdd;
  final VoidCallback onImport;

  static const _iconColor = Colors.white;

  @override
  Widget build(BuildContext context) {
    final urgent = CrmScope.of(context).urgentTaskCount;
    final bell = IconButton(
      tooltip: urgent == 0 ? 'No tasks for today' : '$urgent tasks for today',
      onPressed: onOpenTasks,
      icon: Badge(
        isLabelVisible: urgent > 0,
        label: Text('$urgent'),
        backgroundColor: negative,
        child: const Icon(Icons.notifications_none_rounded, color: _iconColor),
      ),
    );
    final titleText = Text(
      title,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: Colors.white,
      ),
    );
    return Material(
      color: shellBar,
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 52,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: isMobile ? 8 : 20),
            child: Row(
              children: [
                if (isMobile) ...[
                  const BrandMark(size: 36),
                  const SizedBox(width: 6),
                  Expanded(child: titleText),
                ] else ...[
                  const BrandLogo(height: 20, white: true),
                  Container(
                    width: 1,
                    height: 22,
                    margin: const EdgeInsets.symmetric(horizontal: 16),
                    color: Colors.white24,
                  ),
                  Expanded(child: titleText),
                ],
                if (!isMobile) ...[
                  SizedBox(
                    width: 280,
                    height: 34,
                    child: TextField(
                      key: const Key('contact-search'),
                      controller: searchController,
                      onChanged: onQueryChanged,
                      cursorColor: Colors.white,
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                      decoration: InputDecoration(
                        hintText: 'Search dealers, cities...',
                        hintStyle: const TextStyle(
                          color: Colors.white60,
                          fontSize: 13,
                        ),
                        prefixIcon: const Icon(
                          Icons.search_rounded,
                          size: 18,
                          color: Colors.white70,
                        ),
                        suffixIcon: ValueListenableBuilder(
                          valueListenable: searchController,
                          builder: (context, value, _) => value.text.isEmpty
                              ? const SizedBox.shrink()
                              : IconButton(
                                  tooltip: 'Clear',
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    size: 16,
                                    color: Colors.white70,
                                  ),
                                  onPressed: () {
                                    searchController.clear();
                                    onQueryChanged('');
                                  },
                                ),
                        ),
                        filled: true,
                        fillColor: Colors.white.withValues(alpha: 0.12),
                        contentPadding: EdgeInsets.zero,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(corner),
                          borderSide: BorderSide.none,
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(corner),
                          borderSide: const BorderSide(color: Colors.white54),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  bell,
                  const SizedBox(width: 8),
                  _AccountMenu(onImport: onImport),
                ] else ...[
                  IconButton(
                    tooltip: 'Search dealers',
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: const Text('Search dealers'),
                        content: TextField(
                          autofocus: true,
                          controller: searchController,
                          onChanged: onQueryChanged,
                          decoration: const InputDecoration(
                            hintText: 'Shop, city, person or phone',
                            prefixIcon: Icon(Icons.search_rounded),
                          ),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () {
                              searchController.clear();
                              onQueryChanged('');
                              Navigator.pop(context);
                            },
                            child: const Text('Clear'),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text('Done'),
                          ),
                        ],
                      ),
                    ),
                    icon: const Icon(Icons.search_rounded, color: _iconColor),
                  ),
                  bell,
                  IconButton(
                    tooltip: 'Add',
                    onPressed: onQuickAdd,
                    icon: const Icon(Icons.add_rounded, color: _iconColor),
                  ),
                  const SizedBox(width: 4),
                  _AccountMenu(onImport: onImport),
                  const SizedBox(width: 6),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Avatar with settings and data-management actions.
class _AccountMenu extends StatelessWidget {
  const _AccountMenu({required this.onImport});

  final VoidCallback onImport;

  @override
  Widget build(BuildContext context) {
    final store = CrmScope.of(context);
    return PopupMenuButton<String>(
      tooltip: 'Account',
      onSelected: (action) async {
        switch (action) {
          case 'settings':
            showSettingsDialog(context);
          case 'products':
            openProducts(context);
          case 'import':
            onImport();
          case 'export':
            exportDealers(context);
          case 'backup':
            backupData(context);
          case 'restore':
            restoreData(context);
          case 'demo':
            final ok = await confirmDelete(
              context,
              title: 'Restore demo data?',
              message: 'All your current data will be replaced with the sample data.',
              actionLabel: 'Replace',
            );
            if (ok) await store.resetToDemo();
          case 'signout':
            await store.onSignOut?.call();
          case 'clear':
            final ok = await confirmDelete(
              context,
              title: 'Delete everything?',
              message:
                  'All dealers, deals, tasks, activity and products will be '
                  'deleted${store.onSignOut != null ? ' for everyone using the online database' : ''}. '
                  'This cannot be undone.',
            );
            if (ok) await store.clearAll();
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem(
          enabled: false,
          child: Text(
            store.accountEmail == null
                ? store.userName
                : '${store.userName}\n${store.accountEmail}',
            style: const TextStyle(color: muted, fontSize: 12),
          ),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem(value: 'settings', child: Text('Settings')),
        const PopupMenuItem(value: 'products', child: Text('Products')),
        const PopupMenuDivider(),
        const PopupMenuItem(
          value: 'import',
          child: Text('Import dealers (CSV)'),
        ),
        const PopupMenuItem(
          value: 'export',
          child: Text('Export dealers (CSV)'),
        ),
        const PopupMenuItem(value: 'backup', child: Text('Back up all data')),
        const PopupMenuItem(value: 'restore', child: Text('Restore a backup')),
        const PopupMenuDivider(),
        const PopupMenuItem(value: 'demo', child: Text('Restore demo data')),
        const PopupMenuItem(
          value: 'clear',
          child: Text('Delete all data', style: TextStyle(color: danger)),
        ),
        if (store.onSignOut != null) ...[
          const PopupMenuDivider(),
          const PopupMenuItem(value: 'signout', child: Text('Sign out')),
        ],
      ],
      child: _UserAvatar(name: store.userName, radius: 16, onDark: true),
    );
  }
}

class _UserAvatar extends StatelessWidget {
  const _UserAvatar({
    required this.name,
    required this.radius,
    this.onDark = false,
  });

  final String name;
  final double radius;

  /// White on the black shell bar, black elsewhere.
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: radius,
      backgroundColor: onDark ? Colors.white : accent,
      child: Text(
        initialsOf(name),
        style: TextStyle(
          fontSize: radius * 0.62,
          fontWeight: FontWeight.w700,
          color: onDark ? accent : Colors.white,
        ),
      ),
    );
  }
}

/// Fiori side navigation: flat white rows under the shell bar, the
/// selected page marked with a grey background and a black bar.
class _SideNavigation extends StatelessWidget {
  const _SideNavigation({required this.selected, required this.onSelect});

  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final store = CrmScope.of(context);
    final badges = <int, int>{
      1: store.contacts.length,
      2: store.openDeals.length,
      3: store.bikesAtDealers.length,
      4: store.urgentTaskCount,
    };
    return Container(
      width: 240,
      height: double.infinity,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(right: BorderSide(color: line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 8),
          for (var i = 0; i < _destinations.length; i++)
            _NavItem(
              icon: _destinations[i].icon,
              label: _destinations[i].label,
              selected: selected == i,
              badge: badges[i],
              onTap: () => onSelect(i),
            ),
          const Spacer(),
          const Divider(height: 1),
          InkWell(
            onTap: () => showSettingsDialog(context),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
              child: Row(
                children: [
                  _UserAvatar(name: store.userName, radius: 16),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          store.userName,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: ink,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Settings · ${store.currency}',
                          style: const TextStyle(color: muted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.settings_outlined, size: 18, color: muted),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.badge,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int? badge;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? accentSoft : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: 44,
          padding: const EdgeInsets.only(left: 13, right: 16),
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(
                color: selected ? accent : Colors.transparent,
                width: 3,
              ),
            ),
          ),
          child: Row(
            children: [
              Icon(icon, size: 19, color: selected ? accent : muted),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: selected ? accent : ink,
                    fontSize: 14,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                  ),
                ),
              ),
              if (badge != null && badge! > 0)
                Text(
                  '$badge',
                  style: const TextStyle(
                    color: muted,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
