import 'package:material_ui/material_ui.dart';
import 'package:textf/textf.dart';

import '/widgets/example_card.dart';

class BasicFormattingTab extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: const [
        ExampleCard(
          title: 'Bold',
          description: 'Markers: ** or __',
          code: '**bold text**',
          child: Textf('**bold text**'),
        ),
        SizedBox(height: 8),
        ExampleCard(
          title: 'Italic',
          description: 'Markers: * or _',
          code: '*italic text*',
          child: Textf('*italic text*'),
        ),
        SizedBox(height: 8),
        ExampleCard(
          title: 'Bold + Italic',
          description: 'Markers: *** or ___',
          code: '***bold and italic***',
          child: Textf('***bold and italic***'),
        ),
        SizedBox(height: 8),
        ExampleCard(
          title: 'Strikethrough',
          description: 'Markers: ~~',
          code: '~~strikethrough~~',
          child: Textf('~~strikethrough~~'),
        ),
        SizedBox(height: 8),
        ExampleCard(
          title: 'Underline',
          description: 'Markers: ++',
          code: '++underline++',
          child: Textf('++underline++'),
        ),
        SizedBox(height: 8),
        ExampleCard(
          title: 'Highlight',
          description: 'Markers: ==',
          code: '==highlighted==',
          child: Textf('==highlighted=='),
        ),
        SizedBox(height: 8),
        ExampleCard(
          title: 'Inline Code',
          description: 'Markers: `',
          code: '`inline code`',
          child: Textf('`inline code`'),
        ),
        SizedBox(height: 8),
        ExampleCard(
          title: 'Superscript',
          description: 'Markers: ^ (no whitespace inside)',
          code: 'E = mc^2^ or a^log~a~b^ or Task^✅^',
          child: Textf('E = mc^2^ or a^log~a~b^ or Task^✅^'),
        ),
        SizedBox(height: 8),
        ExampleCard(
          title: 'Subscript',
          description: 'Markers: ~ (no whitespace inside)',
          code: 'H~2~O and hot~🔥~',
          child: Textf('H~2~O and hot~🔥~'),
        ),
        SizedBox(height: 16),
      ],
    );
  }
}
