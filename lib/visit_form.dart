import 'package:flutter/material.dart';
import 'book.dart';
import 'storefront.dart';

class VisitForm extends StatefulWidget {
  final Book book;
  const VisitForm(this.book, {super.key});
  @override
  State<VisitForm> createState() => _VisitFormState();
}

class _VisitFormState extends State<VisitForm> {
  final form = GlobalKey<FormState>();
  final name = TextEditingController(), note = TextEditingController();
  Outcome? outcome;
  bool saving = false;
  String? error;

  @override
  void dispose() {
    name.dispose();
    note.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (saving || !form.currentState!.validate()) return;
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await widget.book.add(name.text, outcome!, note.text);
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() {
          saving = false;
          error = 'Could not save. Check available storage and try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !saving,
    child: Scaffold(
      appBar: AppBar(
        title: const Text(
          'Log a visit',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580),
            child: AbsorbPointer(
              absorbing: saving,
              child: Form(
                key: form,
                child: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    const Label('Shop name'),
                    TextFormField(
                      controller: name,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.done,
                      decoration: const InputDecoration(
                        hintText: 'e.g. Maple Market',
                      ),
                      validator:
                          (value) =>
                              value!.trim().isEmpty
                                  ? 'Enter a shop name'
                                  : null,
                    ),
                    const SizedBox(height: 24),
                    const Label('Outcome'),
                    FormField<Outcome>(
                      validator:
                          (value) => value == null ? 'Choose an outcome' : null,
                      builder:
                          (field) => Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 10,
                                runSpacing: 6,
                                children: [
                                  for (final item in Outcome.values)
                                    ChoiceChip(
                                      label: Text(item.label),
                                      selected: item == field.value,
                                      selectedColor: const Color(0xffb6e8c6),
                                      onSelected: (_) {
                                        outcome = item;
                                        field.didChange(item);
                                      },
                                    ),
                                ],
                              ),
                              if (field.hasError)
                                Text(
                                  field.errorText!,
                                  style: TextStyle(
                                    color: Theme.of(context).colorScheme.error,
                                  ),
                                ),
                            ],
                          ),
                    ),
                    const SizedBox(height: 24),
                    const Label('Note (optional)'),
                    TextFormField(
                      controller: note,
                      minLines: 3,
                      maxLines: 6,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        hintText: 'What should you remember?',
                      ),
                    ),
                    const SizedBox(height: 30),
                    if (error != null)
                      Text(
                        error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    FilledButton(
                      onPressed: saving ? null : save,
                      child: Text(saving ? 'Saving…' : 'Save visit'),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Saves on this device, even offline.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: ink),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class Label extends StatelessWidget {
  final String text;
  const Label(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 9),
    child: Text(
      text,
      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
    ),
  );
}
