part of 'main.dart';

Future<int?> choose(BuildContext context, int value) async {
  final now = DateTime.now();
  final initial = date(value).isBefore(now) ? now : date(value);
  final d = await showDatePicker(
    context: context,
    firstDate: DateUtils.dateOnly(now),
    lastDate: DateTime(2099),
    initialDate: initial,
  );
  if (d == null || !context.mounted) return null;
  final time = await showTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(initial),
  );
  return time == null
      ? null
      : stamp(DateTime(d.year, d.month, d.day, time.hour, time.minute));
}

Widget timeButton(
  BuildContext context,
  String title,
  int value,
  ValueChanged<int> change,
) => ListTile(
  contentPadding: EdgeInsets.zero,
  leading: const Icon(Icons.schedule, color: green),
  title: Text(title),
  subtitle: Text(fmt(value)),
  trailing: const Icon(Icons.edit_calendar_outlined),
  onTap: () async {
    final t = await choose(context, value);
    if (t != null && context.mounted) change(t);
  },
);
Widget select(
  String label,
  List options,
  int value,
  ValueChanged<int> change, {
  bool all = true,
}) => DropdownButtonFormField<int>(
  key: ValueKey('$label$value'),
  isExpanded: true,
  initialValue: value,
  decoration: InputDecoration(labelText: label),
  items: [
    if (all) DropdownMenuItem(value: 0, child: Text('All $label')),
    for (final x in options)
      DropdownMenuItem<int>(
        value: x['id'],
        child: Text(x['name'], overflow: TextOverflow.ellipsis),
      ),
  ],
  onChanged: (x) => change(x!),
);

class Editor extends StatefulWidget {
  final Data home;
  final Data? item;
  const Editor(this.home, this.item, {super.key});
  @override
  State<Editor> createState() => _EditorState();
}

class _EditorState extends State<Editor> {
  late final name = TextEditingController(text: widget.item?['name']);
  late final specs = TextEditingController(text: widget.item?['specs']);
  late final stock = TextEditingController(
    text: '${widget.item?['stock'] ?? 1}',
  );
  late int lab = widget.home['labs'].first['id'],
      category = widget.home['categories'].first['id'];
  late final windows = List<Data>.from(widget.item?['windows'] ?? []);
  int start = stamp(DateTime.now()) ~/ 60 * 60 + 60;
  late int end = start + 86400;
  bool busy = false;
  @override
  void dispose() {
    name.dispose();
    specs.dispose();
    stock.dispose();
    super.dispose();
  }

  Future<void> save() async {
    setState(() => busy = true);
    try {
      await api('save', {
        'id': widget.item?['id'] ?? 0,
        'name': name.text,
        'specs': specs.text,
        'stock': int.tryParse(stock.text),
        'category': category,
        'lab': lab,
        'windows': windows,
      });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      notice(e);
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.item?['name'] ?? 'Register equipment')),
    body: ListView(
      padding: const EdgeInsets.all(18),
      children: [
        panel([
          if (widget.item == null) ...[
            input(name, 'Equipment name'),
            select(
              'Category',
              widget.home['categories'],
              category,
              (v) => setState(() => category = v),
              all: false,
            ),
            gap,
            select(
              'Lab / bay',
              widget.home['labs'],
              lab,
              (v) => setState(() => lab = v),
              all: false,
            ),
            gap,
          ],
          input(specs, 'Specifications'),
          input(stock, 'Total units', numeric: true),
        ]),
        panel([
          const Text('Loan windows', style: heading),
          const Text(
            'Add each window before saving. An empty list closes bookings.',
          ),
          for (final w in windows)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(range(w)),
              trailing: IconButton(
                onPressed: () => setState(() => windows.remove(w)),
                icon: const Icon(Icons.remove_circle_outline),
              ),
            ),
          timeButton(context, 'Opens', start, (t) => setState(() => start = t)),
          timeButton(context, 'Closes', end, (t) => setState(() => end = t)),
          OutlinedButton.icon(
            onPressed: () {
              if (end <= start ||
                  windows.any(
                    (w) => w['start_at'] < end && start < w['end_at'],
                  )) {
                notice('Choose a valid, non-overlapping window.');
                return;
              }
              setState(() {
                windows.add({'start_at': start, 'end_at': end});
                windows.sort((a, b) => a['start_at'].compareTo(b['start_at']));
                start = end;
                end += 86400;
              });
            },
            icon: const Icon(Icons.add),
            label: const Text('Add window'),
          ),
        ]),
        FilledButton(
          onPressed: busy ? null : save,
          child: Text('Save equipment (${windows.length} windows)'),
        ),
      ],
    ),
  );
}
