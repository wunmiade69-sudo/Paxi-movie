import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ContentRightsPage extends StatefulWidget {
  const ContentRightsPage({super.key, required this.client});
  final SupabaseClient client;
  @override
  State<ContentRightsPage> createState() => _ContentRightsPageState();
}

class _ContentRightsPageState extends State<ContentRightsPage> {
  bool loading = true;
  bool busy = false;
  String? error;
  String filter = 'all';
  List<Map<String, dynamic>> records = [];

  Future<dynamic> call(Map<String, dynamic> body) async {
    final response = await widget.client.functions.invoke('manage-content-rights', body: body);
    final data = response.data;
    if (data is Map && data['error'] is String) {
      throw Exception(data['error']);
    }
    return data is Map ? data['data'] : data;
  }

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() { loading = true; error = null; });
    try {
      final rows = await call({'action': 'list', 'limit': 100});
      if (mounted) {
        setState(() {
          records = rows is List ? rows.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : [];
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => error = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  Future<void> openDraft([Map<String, dynamic>? row]) async {
    final saved = await Navigator.push<bool>(context, MaterialPageRoute(
      builder: (_) => _RightsDraftPage(client: widget.client, existing: row),
    ));
    if (saved == true) {
      load();
    }
  }

  Future<void> act(Map<String, dynamic> row, String action) async {
    final note = TextEditingController();
    if (action != 'submit') {
      final yes = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
        title: Text('${action[0].toUpperCase()}${action.substring(1)} licence'),
        content: TextField(controller: note, maxLines: 3, decoration: const InputDecoration(labelText: 'Review note')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Confirm')),
        ],
      ));
      if (yes != true) {
        note.dispose();
        return;
      }
    }
    setState(() => busy = true);
    try {
      await call({
        'action': action == 'submit' ? 'submit_for_review' : 'review',
        'id': row['id'],
        if (action != 'submit') 'decision': action,
        if (action != 'submit') 'note': note.text,
      });
      await load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Rights record updated.')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()), backgroundColor: Colors.red));
      }
    } finally {
      note.dispose();
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = filter == 'all' ? records : records.where((r) => r['status'] == filter).toList();
    const filters = ['all', 'draft', 'pending_review', 'approved', 'suspended', 'revoked', 'expired'];
    return Scaffold(
      appBar: AppBar(title: const Text('Content rights'), actions: [
        IconButton(onPressed: loading ? null : load, icon: const Icon(Icons.refresh)),
      ]),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: busy ? null : () => openDraft(), icon: const Icon(Icons.add), label: const Text('New licence'),
      ),
      body: Column(children: [
        SizedBox(height: 58, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
          for (final f in filters) Padding(padding: const EdgeInsets.only(right: 6), child: ChoiceChip(
            label: Text(f.replaceAll('_', ' ')), selected: filter == f, onSelected: (_) => setState(() => filter = f),
          )),
        ])),
        if (loading) const LinearProgressIndicator(),
        if (error != null) Padding(padding: const EdgeInsets.all(16), child: Column(children: [
          Text(error!, textAlign: TextAlign.center),
          TextButton(onPressed: load, child: const Text('Retry')),
        ])),
        Expanded(child: rows.isEmpty
          ? Center(child: Text(loading ? 'Loading rights register…' : 'No rights records in this view.'))
          : ListView.separated(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 100),
            itemCount: rows.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, i) {
              final r = rows[i];
              final status = (r['status'] ?? 'unknown').toString();
              final countries = (r['content_rights_territories'] as List? ?? []).whereType<Map>().map((e) => e['country_code'].toString()).join(', ');
              final permissions = (r['content_rights_permissions'] as List? ?? []).whereType<Map>().map((e) => '${e['permission_type']}: ${e['is_granted'] == true ? 'yes' : 'no'}').join(' · ');
              return Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text((r['content_title'] ?? 'Untitled').toString(), style: Theme.of(context).textTheme.titleMedium)),
                  Chip(label: Text(status.replaceAll('_', ' '))),
                ]),
                Text('${r['content_type'] ?? ''} · ${r['rights_holder'] ?? ''}'),
                Text('Reference: ${r['licence_reference'] ?? ''}'),
                Text('Territory: ${r['territory_mode'] ?? ''}${countries.isEmpty ? '' : ' ($countries)'}'),
                Text('Permissions: $permissions'),
                if (r['review_notes'] != null) Text('Review note: ${r['review_notes']}'),
                const SizedBox(height: 8),
                Wrap(spacing: 6, children: [
                  if (status == 'draft') OutlinedButton(onPressed: busy ? null : () => openDraft(r), child: const Text('Edit')),
                  if (status == 'draft') FilledButton.tonal(onPressed: busy ? null : () => act(r, 'submit'), child: const Text('Submit for review')),
                  if (status == 'pending_review') FilledButton(onPressed: busy ? null : () => act(r, 'approve'), child: const Text('Approve')),
                  if (status == 'approved') OutlinedButton(onPressed: busy ? null : () => act(r, 'suspend'), child: const Text('Suspend')),
                  if (status == 'approved' || status == 'suspended') TextButton(onPressed: busy ? null : () => act(r, 'revoke'), child: const Text('Revoke')),
                ]),
              ])));
            },
          ),
        ),
      ]),
    );
  }
}

class _RightsDraftPage extends StatefulWidget {
  const _RightsDraftPage({required this.client, this.existing});
  final SupabaseClient client;
  final Map<String, dynamic>? existing;
  @override
  State<_RightsDraftPage> createState() => _RightsDraftPageState();
}

class _RightsDraftPageState extends State<_RightsDraftPage> {
  final form = GlobalKey<FormState>();
  final holder = TextEditingController();
  final licensor = TextEditingController();
  final reference = TextEditingController();
  final countries = TextEditingController();
  final conditions = {for (final p in ['streaming', 'download', 'preview', 'advertising']) p: TextEditingController()};
  final permissions = <String, bool>{'streaming': true, 'download': false, 'preview': false, 'advertising': false};
  String type = 'movie';
  String territory = 'worldwide';
  String? contentId;
  DateTime starts = DateTime.now();
  DateTime? expires;
  bool loading = true;
  bool saving = false;
  String? error;
  List<Map<String, dynamic>> catalogue = [];

  @override
  void initState() {
    super.initState();
    final r = widget.existing;
    if (r != null) {
      type = r['content_type'].toString();
      contentId = r['movie_id'] ?? r['series_id'] ?? r['episode_id'];
      holder.text = (r['rights_holder'] ?? '').toString();
      licensor.text = (r['licensor_name'] ?? '').toString();
      reference.text = (r['licence_reference'] ?? '').toString();
      territory = (r['territory_mode'] ?? 'worldwide').toString();
      starts = DateTime.tryParse((r['licence_starts_at'] ?? '').toString()) ?? DateTime.now();
      expires = DateTime.tryParse((r['licence_expires_at'] ?? '').toString());
      countries.text = (r['content_rights_territories'] as List? ?? []).whereType<Map>().map((e) => e['country_code'].toString()).join(', ');
      for (final p in (r['content_rights_permissions'] as List? ?? []).whereType<Map>()) {
        final key = p['permission_type'].toString();
        if (permissions.containsKey(key)) {
          permissions[key] = p['is_granted'] == true;
          conditions[key]!.text = (p['conditions'] ?? '').toString();
        }
      }
    }
    loadCatalogue();
  }

  Future<void> loadCatalogue() async {
    setState(() { loading = true; error = null; });
    try {
      final response = await widget.client.functions.invoke('manage-content-rights', body: {'action': 'catalogue', 'contentType': type, 'limit': 100});
      final data = response.data is Map ? response.data['data'] : null;
      if (mounted) {
        setState(() {
          catalogue = data is List ? data.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : [];
          if (contentId != null && !catalogue.any((e) => e['id'] == contentId)) {
            contentId = null;
          }
        });
      }
    } catch (e) { if (mounted) {
        setState(() => error = e.toString());
      } }
    finally {
      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  Future<void> pickDate(bool expiry) async {
    final date = await showDatePicker(
      context: context,
      initialDate: expiry ? (expires ?? starts.add(const Duration(days: 365))) : starts,
      firstDate: DateTime(2000), lastDate: DateTime(2100),
    );
    if (date != null) {
      setState(() {
        if (expiry) {
          expires = date;
        } else {
          starts = date;
        }
      });
    }
  }

  Future<void> save() async {
    if (!form.currentState!.validate() || contentId == null) {
      setState(() => error = 'Select a catalogue title before saving.');
      return;
    }
    setState(() { saving = true; error = null; });
    try {
      final response = await widget.client.functions.invoke('manage-content-rights', body: {
        'action': 'save_draft',
        if (widget.existing?['id'] != null) 'id': widget.existing!['id'],
        'contentType': type, 'contentId': contentId,
        'rightsHolder': holder.text.trim(),
        'licensorName': licensor.text.trim().isEmpty ? null : licensor.text.trim(),
        'licenceReference': reference.text.trim(),
        'territoryMode': territory,
        'countryCodes': countries.text.split(',').map((e) => e.trim().toUpperCase()).where((e) => e.isNotEmpty).toList(),
        'licenceStartsAt': starts.toUtc().toIso8601String(),
        'licenceExpiresAt': expires?.toUtc().toIso8601String(),
        'permissions': {for (final p in permissions.keys) p: {'granted': permissions[p], 'conditions': conditions[p]!.text.trim()}},
      });
      final data = response.data;
      if (data is Map && data['error'] is String) {
        throw Exception(data['error']);
      }
      if (mounted) {
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        setState(() => error = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) {
        setState(() => saving = false);
      }
    }
  }

  @override
  void dispose() {
    holder.dispose(); licensor.dispose(); reference.dispose(); countries.dispose();
    for (final c in conditions.values) { c.dispose(); }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.existing == null ? 'New rights licence' : 'Edit rights draft')),
    body: Form(key: form, child: ListView(padding: const EdgeInsets.all(18), children: [
      DropdownButtonFormField<String>(
        value: type, decoration: const InputDecoration(labelText: 'Content type'),
        items: const [
          DropdownMenuItem(value: 'movie', child: Text('Movie')),
          DropdownMenuItem(value: 'series', child: Text('Series')),
          DropdownMenuItem(value: 'episode', child: Text('Episode')),
        ],
        onChanged: widget.existing != null ? null : (v) { if (v != null) { setState(() { type = v; contentId = null; }); loadCatalogue(); } },
      ),
      const SizedBox(height: 12),
      if (loading) const LinearProgressIndicator(),
      DropdownButtonFormField<String>(
        value: contentId, isExpanded: true, decoration: const InputDecoration(labelText: 'Catalogue title'),
        items: catalogue.map((e) => DropdownMenuItem<String>(value: e['id'].toString(), child: Text(e['title'].toString(), overflow: TextOverflow.ellipsis))).toList(),
        onChanged: loading ? null : (v) => setState(() => contentId = v),
      ),
      const SizedBox(height: 12),
      field(holder, 'Rights holder', true),
      field(licensor, 'Licensor / distributor (optional)', false),
      field(reference, 'Licence reference', true),
      DropdownButtonFormField<String>(
        value: territory, decoration: const InputDecoration(labelText: 'Territory coverage'),
        items: const [
          DropdownMenuItem(value: 'worldwide', child: Text('Worldwide')),
          DropdownMenuItem(value: 'allowlist', child: Text('Selected countries only')),
          DropdownMenuItem(value: 'blocklist', child: Text('Worldwide except selected countries')),
        ],
        onChanged: (v) => setState(() => territory = v ?? 'worldwide'),
      ),
      if (territory != 'worldwide') TextFormField(
        controller: countries,
        decoration: const InputDecoration(labelText: 'Country codes', hintText: 'NG, GH, GB, US', helperText: 'Two-letter ISO codes separated by commas.'),
        validator: (v) => territory == 'allowlist' && (v == null || v.trim().isEmpty) ? 'Enter at least one country.' : null,
      ),
      ListTile(title: const Text('Licence starts'), subtitle: Text(starts.toLocal().toString().split(' ').first), onTap: () => pickDate(false)),
      ListTile(title: const Text('Licence expires'), subtitle: Text(expires == null ? 'No expiry' : expires!.toLocal().toString().split(' ').first), trailing: expires == null ? null : IconButton(onPressed: () => setState(() => expires = null), icon: const Icon(Icons.clear)), onTap: () => pickDate(true)),
      const Divider(),
      Text('Explicit licence permissions', style: Theme.of(context).textTheme.titleMedium),
      const Text('Only grant what the signed agreement clearly permits. Conditional grants cannot be approved until resolved.'),
      for (final p in permissions.keys) ...[
        SwitchListTile(contentPadding: EdgeInsets.zero, title: Text(p[0].toUpperCase() + p.substring(1)), value: permissions[p]!, onChanged: (v) => setState(() => permissions[p] = v)),
        if (permissions[p]!) TextField(controller: conditions[p], decoration: InputDecoration(labelText: '$p conditions (optional)')),
      ],
      if (error != null) Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
      const SizedBox(height: 12),
      FilledButton.icon(onPressed: saving || loading ? null : save, icon: saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.save), label: const Text('Save draft')),
    ])),
  );

  Widget field(TextEditingController controller, String label, bool required) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: TextFormField(controller: controller, decoration: InputDecoration(labelText: label),
      validator: required ? (v) => v == null || v.trim().length < 2 ? 'Enter $label' : null : null),
  );
}
