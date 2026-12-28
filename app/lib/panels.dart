part of 'main.dart';

class Desk extends StatefulWidget {
  final Data home;
  final Future<void> Function() refresh;
  final VoidCallback logout;
  const Desk(this.home, this.refresh, this.logout, {super.key});
  @override
  State<Desk> createState() => _DeskState();
}

class _DeskState extends State<Desk> {
  Data get h => widget.home;
  String get role => h['me']['role'];
  bool get student => role == 'student';
  bool get admin => role == 'admin';
  int tab = 0, cat = 0, lab = 0;
  String status = 'All', query = '';
  DateTime? day;
  bool busy = false;
  Timer? timer;
  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(minutes: 1), (_) => widget.refresh());
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> action(
    String op,
    Data x,
    String title, [
    Data request = const {},
  ]) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(
          op == 'book'
              ? '${x['name']} × ${request['qty']}\n${x['station']}\n${range(request)}'
              : '${x['name']} • Loan #${x['id']}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Go back'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => busy = true);
    try {
      await api(op, {'id': x['id'], if (op == 'book') ...request});
      if (!mounted) return;
      setState(() {
        tab = 1;
        status = 'All';
        lab = cat = 0;
        day = null;
      });
      notice(
        op == 'book'
            ? 'Reservation confirmed. Check My loans.'
            : 'Loan updated.',
      );
    } catch (e) {
      notice(e);
    } finally {
      if (mounted) {
        await widget.refresh();
        if (mounted) setState(() => busy = false);
      }
    }
  }

  Future<void> edit([Data? item]) async {
    final done = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => Editor(h, item)),
    );
    if (done == true && mounted) await widget.refresh();
  }

  bool matches(Data x) =>
      (cat == 0 || x['category'] == cat) && (lab == 0 || x['lab'] == lab);
  Widget filters() => Column(
    children: [
      select(
        'categories',
        h['categories'],
        cat,
        (v) => setState(() => cat = v),
      ),
      gap,
      select('labs', h['labs'], lab, (v) => setState(() => lab = v)),
    ],
  );
  List<Widget> catalog() {
    final list = (h['items'] as List)
        .cast<Data>()
        .where(
          (x) =>
              matches(x) &&
              x['name'].toString().toLowerCase().contains(query.toLowerCase()),
        )
        .toList();
    return [
      if (!student && !admin) ...[
        FilledButton.icon(
          onPressed: edit,
          icon: const Icon(Icons.add),
          label: const Text('Register equipment'),
        ),
        gap,
      ],
      panel([
        TextField(
          onChanged: (v) => setState(() => query = v),
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            hintText: 'Find equipment',
          ),
        ),
        gap,
        filters(),
      ]),
      ...[
        if (list.isEmpty)
          panel([
            const Text('No matches', style: heading),
            const Text(
              'Try another time or filter and check your existing loans.',
            ),
          ]),
        for (final x in list)
          panel([
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: mint,
                  foregroundColor: ink,
                  child: Icon(switch (x['category']) {
                    1 => Icons.memory,
                    2 => Icons.smart_toy_outlined,
                    3 => Icons.view_in_ar_outlined,
                    _ => Icons.photo_camera_outlined,
                  }),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(x['name'], style: heading)),
              ],
            ),
            gap,
            Text(
              '${x['category_name']}  /  ${x['station']}',
              style: const TextStyle(color: green, fontWeight: FontWeight.bold),
            ),
            gap,
            Text(x['specs']),
            gap,
            Text("${x['stock']} units • Bay capacity ${x['capacity']}"),
            ...[
              Text('Managed by ${x['attendant']}'),
              for (final w in x['windows'])
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.date_range),
                  title: Text(range(w)),
                ),
              if ((x['windows'] as List).isEmpty) const Text('Bookings closed'),
              if (!admin)
                OutlinedButton(
                  onPressed: () => edit(x),
                  child: const Text('Edit stock & windows'),
                ),
            ],
          ]),
      ],
    ];
  }

  List<Widget> ledger() {
    final now = stamp(DateTime.now());
    final list = (h['loans'] as List)
        .cast<Data>()
        .where(
          (x) =>
              matches(x) &&
              (status == 'All' || x['status'] == status) &&
              (day == null ||
                  (x['start_at'] <
                          stamp(
                            DateTime(day!.year, day!.month, day!.day + 1),
                          ) &&
                      x['end_at'] > stamp(day!))),
        )
        .toList();
    return [
      panel([
        if (admin) ...[
          filters(),
          gap,
          OutlinedButton.icon(
            onPressed: () async {
              final v = await showDatePicker(
                context: context,
                firstDate: DateTime(2020),
                lastDate: DateTime(2099),
                initialDate: day ?? DateTime.now(),
              );
              if (mounted) setState(() => day = v);
            },
            icon: const Icon(Icons.calendar_month),
            label: Text(
              day == null ? 'Filter by date' : day.toString().split(' ')[0],
            ),
          ),
          if (day != null)
            TextButton(
              onPressed: () => setState(() => day = null),
              child: const Text('Clear date'),
            ),
        ],
        Wrap(
          spacing: 6,
          children: [
            for (final s in [
              'All',
              'reserved',
              'active',
              'returned',
              'cancelled',
              'missed',
            ])
              ChoiceChip(
                label: Text(s == 'reserved' ? 'Upcoming' : s),
                selected: status == s,
                onSelected: (_) => setState(() => status = s),
              ),
          ],
        ),
      ]),
      if (list.isEmpty) const Center(child: Text('No loans in this view.')),
      for (final x in list)
        panel([
          Text(
            '#${x['id']}   /   ${x['status'].toString().toUpperCase()}${x['status'] == 'active' && x['end_at'] <= now ? '  •  OVERDUE' : ''}',
            style: const TextStyle(color: green, fontWeight: FontWeight.bold),
          ),
          gap,
          Text('${x['name']} × ${x['qty']}', style: heading),
          Text('${x['borrower']}  •  ${x['station']}'),
          gap,
          Text(range(x)),
          if (x['returned_at'] != null)
            Text('Returned ${fmt(x['returned_at'])}'),
          if (student && x['status'] == 'reserved')
            TextButton(
              onPressed: () => action('cancel', x, 'Cancel reservation?'),
              child: const Text('Cancel reservation'),
            ),
          if (!student && !admin && x['status'] == 'reserved')
            FilledButton(
              onPressed: now >= x['start_at']
                  ? () => action('pickup', x, 'Hand over equipment?')
                  : null,
              child: const Text('Check out'),
            ),
          if (!admin && x['status'] == 'active') ...[
            gap,
            FilledButton(
              onPressed: () => action('return', x, 'Equipment handed back?'),
              child: const Text('Confirm return'),
            ),
          ],
        ]),
    ];
  }

  Widget chart(bool people) {
    final scores = <int, int>{};
    final labels = <int, String>{};
    for (final x in h['loans']) {
      if (['missed', 'cancelled'].contains(x['status'])) continue;
      final int id = x[people ? 'student' : 'item'];
      labels[id] = x[people ? 'borrower' : 'name'];
      scores[id] = (scores[id] ?? 0) + 1;
    }
    final ids = scores.keys.toList()
      ..sort((a, b) => scores[b]!.compareTo(scores[a]!));
    return panel([
      Text(
        people ? 'Top borrowers' : 'Most requested equipment',
        style: heading,
      ),
      const Text('By loan count • All dates'),
      gap,
      if (ids.isEmpty) const Text('No qualifying loans yet.'),
      for (final id in ids.take(5)) ...[
        Row(
          children: [
            Expanded(child: Text('${labels[id]}  #$id')),
            Text('${scores[id]}'),
          ],
        ),
        const SizedBox(height: 6),
        LinearProgressIndicator(
          value: scores[id]! / scores[ids.first]!,
          minHeight: 12,
          borderRadius: BorderRadius.circular(8),
          color: people ? green : const Color(0xff5464ab),
        ),
        gap,
      ],
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final titles = admin
        ? ['Directory', 'Ledger', 'Analytics']
        : student
        ? ['Explore', 'My loans', 'Reminders']
        : ['Inventory', 'Loans', 'Reminders'];
    final alerts = h['alerts'] as List;
    return Scaffold(
      appBar: AppBar(
        title: Text(titles[tab], style: heading),
        actions: [
          IconButton(
            onPressed: busy ? null : widget.refresh,
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
          ),
          IconButton(
            onPressed: busy ? null : widget.logout,
            icon: const Icon(Icons.logout),
            tooltip: 'Sign out',
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: busy
            ? null
            : (v) => setState(() {
                tab = v;
                cat = lab = 0;
                query = '';
              }),
        destinations: [
          for (int i = 0; i < 3; i++)
            NavigationDestination(
              icon: Icon(
                [
                  Icons.grid_view_rounded,
                  Icons.receipt_long_outlined,
                  admin ? Icons.bar_chart : Icons.notifications_outlined,
                ][i],
              ),
              label: titles[i],
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (busy) const LinearProgressIndicator(),
            Expanded(
              child: AbsorbPointer(
                absorbing: busy,
                child: ListView(
                  key: ValueKey(tab),
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (!student || tab != 0)
                      banner(
                        ['${h['me']['name']}', titles[1], titles[2]][tab],
                        '${role.toUpperCase()}    /    ${h['loans'].length} loans    /    ${admin ? h['items'].length : alerts.length} ${admin ? 'items' : 'alerts'}',
                      ),
                    if (tab == 0) ...[
                      if (admin)
                        panel([
                          const Text('Attendants', style: heading),
                          for (final u in h['staff'])
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(u['name']),
                              subtitle: Text(u['email']),
                            ),
                        ]),
                      if (student)
                        Explore(
                          h,
                          (item, selection) => action(
                            'book',
                            item,
                            'Reserve equipment?',
                            selection,
                          ),
                        )
                      else
                        ...catalog(),
                    ],
                    if (tab == 1) ...ledger(),
                    if (tab == 2)
                      if (admin) ...[
                        chart(true),
                        chart(false),
                      ] else ...[
                        const Text(
                          'Pickup and return reminders appear here one hour ahead. Check your email when away from the app.',
                        ),
                        gap,
                        if (alerts.isEmpty) const Text('You’re all caught up.'),
                        for (final a in alerts)
                          panel([
                            Text(
                              '${a['kind'].toString().toUpperCase()}  /  #${a['id']}',
                            ),
                            Text(a['name'], style: heading),
                            Text(fmt(a['due'] + 3600)),
                          ]),
                      ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// The home response is the catalogue. The search response contains only
// bookable items, so a missing ID must never remove an item from Explore.
class Explore extends StatefulWidget {
  final Data home;
  final Future<void> Function(Data item, Data selection) reserve;
  final Future<Data> Function(String, Data) lookup;
  const Explore(this.home, this.reserve, {this.lookup = api, super.key});
  @override
  State<Explore> createState() => _ExploreState();
}

class _ExploreState extends State<Explore> {
  final query = TextEditingController();
  int category = 0, lab = 0, qty = 1, revision = 0;
  int start = (stamp(DateTime.now()) ~/ 3600 + 2) * 3600;
  late int end = start + 3600;
  bool onlyFree = false;
  Map<int, int>? free;
  String? failure;
  Data get selection => {'start_at': start, 'end_at': end, 'qty': qty};
  bool get valid => start > stamp(DateTime.now()) && end > start;

  @override
  void initState() {
    super.initState();
    check();
  }

  @override
  void didUpdateWidget(Explore oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.home != widget.home) check();
  }

  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }

  Future<void> check() async {
    final ticket = ++revision;
    free = null;
    failure = null;
    if (!valid) return;
    try {
      // Always query one unit so we can show how many remain even when
      // the student requests more than the remaining capacity.
      final response = await widget.lookup('search', {...selection, 'qty': 1});
      if (!mounted || ticket != revision) return;
      final counts = <int, int>{
        for (final row in response['items'] as List)
          row['id'] as int: row['left'] as int,
      };
      setState(() => free = counts);
    } catch (_) {
      if (mounted && ticket == revision) {
        setState(
          () => failure =
              'Could not check availability. Check your connection and retry.',
        );
      }
    }
  }

  void changeTime(int value, bool pickup) {
    setState(() {
      if (pickup) {
        start = value;
        if (end <= start) end = start + 3600;
      } else {
        end = value;
      }
    });
    check();
  }

  String? conflict() {
    for (final loan in widget.home['loans'] as List) {
      final active = loan['status'] == 'active';
      if (active && loan['end_at'] <= stamp(DateTime.now())) {
        return 'Your ${loan['name']} loan is overdue. Return it before reserving again.';
      }
      if ((active || loan['status'] == 'reserved') &&
          loan['start_at'] < end &&
          loan['end_at'] > start) {
        return 'You already have ${loan['name']} booked until ${fmt(loan['end_at'])}. Choose another time.';
      }
    }
    return null;
  }

  Widget equipment(Data item, bool known, bool blocked) {
    final count = free?[item['id']] ?? 0;
    final ok = known && !blocked && count >= qty;
    final color = !known
        ? Colors.blueGrey.shade700
        : ok
        ? green
        : const Color(0xffab2b30);
    final label = known
        ? (ok ? 'Available' : 'Unavailable')
        : (failure != null
              ? 'Unconfirmed'
              : valid
              ? 'Checking…'
              : 'Choose time');
    final open = (item['windows'] as List).any(
      (w) => w['start_at'] <= start && w['end_at'] >= end,
    );
    final details = !known || blocked
        ? '${item['stock']} total units'
        : !open
        ? 'Outside loan hours · ${item['stock']} total'
        : '$count of ${item['stock']} available for this time';
    return panel([
      Row(
        children: [
          CircleAvatar(
            backgroundColor: mint,
            foregroundColor: ink,
            child: Icon(switch (item['category']) {
              1 => Icons.memory,
              2 => Icons.smart_toy_outlined,
              3 => Icons.view_in_ar_outlined,
              _ => Icons.photo_camera_outlined,
            }),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(item['name'], style: heading)),
        ],
      ),
      const SizedBox(height: 12),
      Wrap(
        spacing: 10,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: color.withAlpha(22),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Text(
              label,
              style: TextStyle(fontWeight: FontWeight.bold, color: color),
            ),
          ),
          Text(details, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
      gap,
      Text(
        '${item['category_name']}  /  ${item['station']}',
        style: const TextStyle(color: green, fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 5),
      Text(item['specs']),
      gap,
      FilledButton(
        key: ValueKey("reserve-${item['id']}"),
        onPressed: ok
            ? () async {
                if (!valid) {
                  setState(() {});
                  return;
                }
                await widget.reserve(item, selection);
                if (mounted) {
                  setState(() {});
                  check();
                }
              }
            : null,
        child: Text('Reserve × $qty'),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final known = valid && free != null;
    final overlap = valid ? conflict() : null;
    final issue = !valid
        ? 'Choose a future pickup and a later return.'
        : failure ?? overlap;
    final items = (widget.home['items'] as List)
        .cast<Data>()
        .where(
          (item) =>
              (category == 0 || item['category'] == category) &&
              (lab == 0 || item['lab'] == lab) &&
              item['name'].toString().toLowerCase().contains(
                query.text.trim().toLowerCase(),
              ),
        )
        .toList();
    final options = items
        .where(
          (item) => known && overlap == null && (free?[item['id']] ?? 0) >= qty,
        )
        .toList();
    final shown = onlyFree && known ? options : items;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        panel([
          TextField(
            controller: query,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: 'Find equipment',
              isDense: true,
              suffixIcon: query.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      onPressed: () => setState(query.clear),
                      icon: const Icon(Icons.close),
                    ),
            ),
          ),
          const SizedBox(height: 8),
          for (final pickup in [true, false])
            TextButton(
              onPressed: () async {
                final value = await choose(context, pickup ? start : end);
                if (value != null && mounted) changeTime(value, pickup);
              },
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              child: Row(
                children: [
                  Expanded(child: Text(pickup ? 'Pickup' : 'Return')),
                  Flexible(flex: 3, child: Text(fmt(pickup ? start : end))),
                  const SizedBox(width: 6),
                  const Icon(Icons.edit_calendar_outlined, size: 18),
                ],
              ),
            ),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            childrenPadding: const EdgeInsets.only(bottom: 8),
            title: Text(
              'Filters · $qty ${qty == 1 ? 'unit' : 'units'}${lab != 0 || category != 0 ? ' · active' : ''}',
            ),
            children: [
              gap,
              select(
                'categories',
                widget.home['categories'],
                category,
                (v) => setState(() => category = v),
              ),
              gap,
              select(
                'labs',
                widget.home['labs'],
                lab,
                (v) => setState(() => lab = v),
              ),
              gap,
              Row(
                children: [
                  const Expanded(child: Text('Units')),
                  IconButton(
                    tooltip: 'Fewer units',
                    onPressed: qty > 1 ? () => setState(() => qty--) : null,
                    icon: const Icon(Icons.remove_circle_outline),
                  ),
                  Text('$qty'),
                  IconButton(
                    tooltip: 'More units',
                    onPressed: qty < 9999 ? () => setState(() => qty++) : null,
                    icon: const Icon(Icons.add_circle_outline),
                  ),
                ],
              ),
            ],
          ),
          if (issue != null) ...[
            gap,
            Text(issue, style: const TextStyle(color: Color(0xff90291c))),
          ],
          if (failure != null)
            TextButton(
              onPressed: () {
                setState(() {});
                check();
              },
              child: const Text('Retry'),
            ),
        ]),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              known
                  ? '${options.length} of ${items.length} available'
                  : '${items.length} items',
              style: const TextStyle(fontWeight: FontWeight.w700, color: ink),
            ),
            FilterChip(
              label: const Text('Available only'),
              selected: onlyFree,
              onSelected: (v) => setState(() => onlyFree = v),
            ),
          ],
        ),
        gap,
        if (shown.isEmpty)
          panel([
            Text(
              items.isEmpty
                  ? 'No matching equipment'
                  : 'No items available at this time',
              style: heading,
            ),
            TextButton(
              onPressed: () => setState(() {
                category = lab = 0;
                qty = 1;
                onlyFree = false;
                query.clear();
              }),
              child: const Text('Show all equipment'),
            ),
          ]),
        for (final item in shown) equipment(item, known, overlap != null),
      ],
    );
  }
}
