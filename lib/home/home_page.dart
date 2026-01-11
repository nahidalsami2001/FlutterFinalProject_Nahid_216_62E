import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _client = Supabase.instance.client;
  final _todoCtrl = TextEditingController();

  bool _loading = true;
  List<Map<String, dynamic>> _todos = [];

  String get _uid => _client.auth.currentUser!.id;

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  void initState() {
    super.initState();
    _loadTodos();
  }

  Future<void> _loadTodos() async {
    setState(() => _loading = true);
    try {
      final res = await _client
          .from('todos')
          .select()
          .eq('user_id', _uid)
          .order('created_at', ascending: false);

      _todos = (res as List).cast<Map<String, dynamic>>();
    } catch (_) {
      _snack('Failed to load todos');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _addTodo() async {
    final title = _todoCtrl.text.trim();
    if (title.isEmpty) return;

    FocusScope.of(context).unfocus();
    _todoCtrl.clear();

    try {
      await _client.from('todos').insert({
        'user_id': _uid,
        'title': title,
        'is_done': false,
      });
      await _loadTodos();
    } catch (_) {
      _snack('Failed to add todo');
    }
  }

  Future<void> _toggleDone(Map<String, dynamic> todo) async {
    try {
      await _client
          .from('todos')
          .update({'is_done': !((todo['is_done'] as bool?) ?? false)})
          .eq('id', todo['id']);

      // instant UI feel (optional)
      setState(() {
        final idx = _todos.indexWhere((t) => t['id'] == todo['id']);
        if (idx != -1) {
          _todos[idx] = {
            ..._todos[idx],
            'is_done': !((todo['is_done'] as bool?) ?? false),
          };
        }
      });
    } catch (_) {
      _snack('Failed to update todo');
    }
  }

  Future<void> _deleteTodo(String id) async {
    try {
      await _client.from('todos').delete().eq('id', id);
      setState(() => _todos.removeWhere((t) => t['id'] == id));
      _snack('Deleted');
    } catch (_) {
      _snack('Failed to delete todo');
    }
  }

  Future<void> _editTodo(Map<String, dynamic> todo) async {
    final controller = TextEditingController(
      text: (todo['title'] ?? '').toString(),
    );

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit Todo'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Todo title',
            border: OutlineInputBorder(),
          ),
          onSubmitted: (_) => Navigator.pop(context, 'save'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, 'save'),
            child: const Text('Save'),
          ),
        ],
      ),
    ).then((result) async {
      if (result != 'save') return;

      final newTitle = controller.text.trim();
      if (newTitle.isEmpty) {
        _snack('Title can’t be empty');
        return;
      }

      try {
        await _client
            .from('todos')
            .update({'title': newTitle})
            .eq('id', todo['id']);

        setState(() {
          final idx = _todos.indexWhere((t) => t['id'] == todo['id']);
          if (idx != -1) _todos[idx] = {..._todos[idx], 'title': newTitle};
        });

        _snack('Updated');
      } catch (_) {
        _snack('Failed to edit todo');
      }
    });
  }

  Future<void> _logout() async {
    await _client.auth.signOut();
  }

  Widget _header(String email) {
    final total = _todos.length;
    final done = _todos.where((t) => (t['is_done'] as bool?) ?? false).length;

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Welcome 👋',
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              email.isEmpty ? 'Signed in' : email,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _statChip(label: 'Total', value: '$total'),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _statChip(label: 'Done', value: '$done'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _statChip({required String label, required String value}) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodyMedium),
          Text(
            value,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }

  Widget _composer() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _todoCtrl,
              decoration: InputDecoration(
                hintText: 'Add a new todo...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
              ),
              onSubmitted: (_) => _addTodo(),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            height: 50,
            child: FilledButton.icon(
              onPressed: _addTodo,
              icon: const Icon(Icons.add),
              label: const Text('Add'),
              style: FilledButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.task_alt,
              size: 60,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 10),
            Text(
              'No todos yet',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              'Add your first task above ✨',
              style: Theme.of(context).textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _todoTile(Map<String, dynamic> t) {
    final done = (t['is_done'] as bool?) ?? false;
    final title = (t['title'] ?? '').toString();

    return Dismissible(
      key: ValueKey(t['id']),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        decoration: BoxDecoration(
          color: Colors.red.withOpacity(0.15),
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Icon(Icons.delete_outline),
      ),
      confirmDismiss: (_) async {
        return await showDialog<bool>(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text('Delete todo?'),
            content: const Text('This action cannot be undone.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Delete'),
              ),
            ],
          ),
        );
      },
      onDismissed: (_) => _deleteTodo(t['id'] as String),
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: ListTile(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          leading: Checkbox(value: done, onChanged: (_) => _toggleDone(t)),
          title: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              decoration: done ? TextDecoration.lineThrough : null,
              fontWeight: FontWeight.w600,
            ),
          ),
          subtitle: Text(
            done ? 'Completed' : 'Tap to complete • Long press to edit',
          ),
          onTap: () => _toggleDone(t),
          onLongPress: () => _editTodo(t),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => _editTodo(t),
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () => _deleteTodo(t['id'] as String),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final email = _client.auth.currentUser?.email ?? '';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Todo'),
        actions: [
          IconButton(onPressed: _loadTodos, icon: const Icon(Icons.refresh)),
          IconButton(onPressed: _logout, icon: const Icon(Icons.logout)),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadTodos,
        child: ListView(
          children: [
            _header(email),
            _composer(),
            if (_loading)
              const Padding(
                padding: EdgeInsets.only(top: 40),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_todos.isEmpty)
              SizedBox(
                height: MediaQuery.of(context).size.height * 0.55,
                child: _emptyState(),
              )
            else
              const SizedBox(height: 8),
            if (!_loading && _todos.isNotEmpty) ..._todos.map(_todoTile),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
