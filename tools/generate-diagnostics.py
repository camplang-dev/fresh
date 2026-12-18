#!/usr/bin/env python3
"""Generates the diagnostic enumerations, catalog and maps of the Camp compiler.

Usage: tools/generate-diagnostics.py [--check]

Reads projects/camp-compiler/diagnostics/diagnostics.def, the one table every compiler diagnostic
is declared in (its header describes the format), and writes
  - modules/camp-diagnostics/src/camp_diagnostic_catalog.camp
  - modules/camp-diagnostics/src/camp_diagnostic_frontend_maps.camp
  - modules/camp-frontend/src/camp_frontend_diagnostic_table.camp
  - modules/camp-service/src/camp_service_diagnostic_table.camp
  - modules/camp-semantics/src/camp_body_diagnostic_codes.camp
  - modules/camp-semantics/src/camp_signature_diagnostic_codes.camp
  - modules/camp-semantics/src/camp_type_diagnostic_codes.camp
  - modules/camp-symbols/src/camp_symbol_diagnostic_codes.camp
  - the stage enumerations of the lexer, parser, configuration, response-file, WIR and lowering failures
With --check nothing is written; the exit status is 1 when a generated file is not current, so a
build or a review can fail on a stale table.
"""
import os
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'projects', 'camp-compiler')
TABLE = os.path.join(ROOT, 'diagnostics', 'diagnostics.def')
MODULES = os.path.join(ROOT, 'modules')

# The contexts whose failures can carry a related location and arguments, and what an argument
# `form:source` means: how the symbol is written, and which field of the failure names it.
SHAPED = ('body', 'signature', 'constant')
FORMS = {'name': 'NAME', 'namespace': 'NAMESPACE', 'qualified': 'QUALIFIED_NAMESPACE'}
SOURCES = {'subject': 'SUBJECT', 'other': 'OTHER_SUBJECT', 'detail': 'DETAIL'}

SERVICE_FILE = 'camp-service/src/camp_service_diagnostic_table.camp'
CATALOG_FILE = 'camp-diagnostics/src/camp_diagnostic_catalog.camp'
FRONTEND_MAPS_FILE = 'camp-diagnostics/src/camp_diagnostic_frontend_maps.camp'
INPUT_DIAGNOSTICS = ('lexer', 'parser', 'configuration', 'request')
FRONTEND_TABLE = 'camp-frontend/src/camp_frontend_diagnostic_table.camp'
FRONTEND_DIAGNOSTICS = ('body', 'signature', 'symbol', 'type', 'constant', 'spec', 'iterator', 'lowering', 'emission')
SERVICE_DIAGNOSTICS = ('execution', 'session')

# One stage enumeration generated from the table. `visibility` is how the enum is declared.
STAGES = {
    'body': ('camp-semantics/src/camp_body_diagnostic_codes.camp', 'public', 'SemanticBodyDiagnosticCode',
             'Classifies failures found while binding one executable body.'),
    'signature': ('camp-semantics/src/camp_signature_diagnostic_codes.camp', 'public',
                  'SemanticSignatureDiagnosticCode',
                  'Classifies declaration-signature and API-surface failures.'),
    'type': ('camp-semantics/src/camp_type_diagnostic_codes.camp', 'public', 'SemanticDiagnosticCode',
             'Classifies stable type-binding and layout diagnostics.'),
    'symbol': ('camp-symbols/src/camp_symbol_diagnostic_codes.camp', 'public', 'SymbolDiagnosticCode',
               'Classifies declaration-index diagnostics and lookup failures.'),
    'lexer': ('camp-syntax/src/camp_lexer_diagnostic_codes.camp', 'export', 'LexerDiagnosticCode',
              'Classifies a lexical issue while preserving the source stream.'),
    'parser': ('camp-syntax/src/camp_parser_diagnostic_codes.camp', 'export', 'ParserDiagnosticCode',
               'Classifies a syntax issue reported by the recovering parser.'),
    'configuration': ('camp-build/src/camp_configuration_diagnostic_codes.camp', 'export',
                      'ConfigurationDiagnosticCode', 'Classifies configuration-resolution diagnostics.'),
    'request': ('camp-build/src/camp_request_failure_kinds.camp', 'export', 'BuildRequestFailureKind',
                'Classifies a response-file expansion failure without relying on host I/O.'),
    'wir': ('camp-wir/src/camp_wir_diagnostic_codes.camp', 'public', 'CampWirDiagnosticCode',
            'Classifies a stable Camp-to-WIR lowering failure.'),
    'lowering': ('camp-lowering/src/camp_lowering_diagnostic_codes.camp', 'public', 'LoweringDiagnosticCode',
                 'Classifies stable lowering validation failures.'),
}

# A map from a binder's own codes to service codes.
#   name: the table keyword; stage: the stage enumeration it reads (declared here when generated);
#   enum: the type of the parameter; function: the generated function; default: the result for a
#   member the table does not list (a service code, or an expression when it contains a parenthesis);
#   doc: the function's documentation; message: for a stage whose failures also name a message
#   template, the function that returns it and the default it returns.
MAPS = [
    ('body', 'body', 'SemanticBodyDiagnosticCode', 'compilationBodyDiagnosticCode', 'NONE',
     'Maps one body-binding failure code to its service diagnostic, or NONE when the failure has no\n'
     'diagnostic of its own.'),
    ('signature', 'signature', 'SemanticSignatureDiagnosticCode', 'compilationSignatureDiagnosticCode',
     'SEMANTIC_INVALID', 'Maps one signature-binding failure code to its service diagnostic.'),
    ('symbol', 'symbol', 'SymbolDiagnosticCode', 'compilationSymbolDiagnosticCode', 'SEMANTIC_INVALID',
     'Maps one declaration-index failure code to its service diagnostic.'),
    ('type', 'type', 'SemanticDiagnosticCode', 'compilationTypeDiagnosticCode', 'SEMANTIC_INVALID',
     'Maps one type-binding failure code to its service diagnostic.'),
    ('constant', 'body', 'SemanticBodyDiagnosticCode', 'compilationConstantDiagnosticCode',
     'SEMANTIC_INVALID', 'Maps one constant-evaluation failure code to its service diagnostic.'),
    ('spec', None, 'SemanticSpecError', 'compilationSpecDiagnosticCode', 'SEMANTIC_UNKNOWN_SPEC',
     'Maps one specifier error to its service diagnostic.'),
    ('iterator', None, 'SemanticIteratorTypeError', 'compilationIteratorDiagnosticCode', 'NONE',
     'Maps one iterator-type error to its service diagnostic, or NONE when it has none.'),
    ('lexer', 'lexer', 'LexerDiagnosticCode', 'compilerLexerDiagnosticCode', 'SYNTAX_RESOURCE_LIMIT',
     'Maps one lexer diagnostic code to its service diagnostic.',
     ('compilerLexerDiagnosticMessage', 'RESOURCE_LIMIT')),
    ('parser', 'parser', 'ParserDiagnosticCode', 'compilerParserDiagnosticCode', 'SYNTAX_RESOURCE_LIMIT',
     'Maps one parser diagnostic code to its service diagnostic.',
     ('compilerParserDiagnosticMessage', 'RESOURCE_LIMIT')),
    ('configuration', 'configuration', 'ConfigurationDiagnosticCode', 'compilationConfigurationDiagnosticCode',
     'BUILD_RESOURCE_LIMIT', 'Maps one configuration-resolution failure to its service diagnostic.',
     ('compilationConfigurationDiagnosticMessage', 'RESOURCE_LIMIT')),
    ('request', 'request', 'BuildRequestFailureKind', 'buildRequestFailureCode', 'BUILD_RESPONSE_INVALID_PATH',
     'Maps one response-file expansion failure to its service diagnostic.',
     ('buildRequestFailureMessage', 'RESPONSE_INVALID_PATH')),
    ('execution', 'wir', 'CampWirDiagnosticCode', 'compilationExecutionDiagnostic', 'EXECUTION_FAILED',
     'Maps one execution failure to its service diagnostic.'),
    ('session', 'wir', 'CampWirDiagnosticCode', 'compilationSessionDiagnostic',
     'compilationExecutionDiagnostic(code)', 'Maps one failure to create an execution session to its service diagnostic.'),
    ('emission', 'wir', 'CampWirDiagnosticCode', 'compilationEmissionDiagnostic', 'WIR_EMISSION_FAILED',
     'Maps one WIR emission failure to its service diagnostic.'),
    ('lowering', 'lowering', 'LoweringDiagnosticCode', 'compilationLoweringDiagnosticCode', 'SEMANTIC_INVALID',
     'Maps one lowering validation failure to its service diagnostic.'),
]

SERVICE_CODE_DOC = 'Classifies stable diagnostics produced by the current compiler-service API.'
SERVICE_MESSAGE_DOC = 'Identifies a localizable diagnostic message template without storing text.'


class TableError(Exception):
    pass


def parse(path):
    """Returns (sharedmessages, members, diagnostics) read from the table."""
    shared = []                                       # [[name, text, ordinal or None]]
    members = {stage: [] for stage in STAGES}        # stage -> [[name, doc lines, ordinal or None]]
    diagnostics = []                                  # {code, message, severity, text, maps}
    declared = set()
    current = None                                    # the doc target: a member entry
    last_shared = None                                # the sharedmessage a `text` line belongs to
    with open(path) as handle:
        lines = handle.read().split('\n')
    if lines and lines[-1] == '':
        lines.pop()

    def ordinal_of(word, where):
        if word is None:
            return None
        if not word.isdigit():
            raise TableError('%s: %s is not a number' % (where, word))
        return int(word)

    def declare(stage, name, ordinal, where):
        nonlocal current
        key = (stage, name)
        if key in declared:
            if ordinal is not None:
                raise TableError('%s: %s %s is already declared; only its first line carries a number' % (where, stage, name))
            current = None
            return
        declared.add(key)
        current = [name, [], ordinal]
        members[stage].append(current)

    for number, line in enumerate(lines, 1):
        where = '%s:%d' % (os.path.basename(path), number)
        if line.startswith('\t\t///'):
            if current is None:
                raise TableError('%s: a doc line follows no newly declared member' % where)
            current[1].append(line[5:].lstrip(' '))
            continue
        if not line.strip() or line.startswith('#'):
            current = None
            last_shared = None
            continue
        words = line.split(None, 2)
        if not line.startswith('\t'):
            current = None
            last_shared = None
            parts = line.split()
            if parts[0] == 'sharedmessage' and len(parts) in (2, 3):
                shared.append([parts[1], '', ordinal_of(parts[2] if len(parts) == 3 else None, where)])
                last_shared = shared[-1]
            elif parts[0] == 'member' and len(parts) in (3, 4):
                stage, name = parts[1:3]
                if stage not in STAGES:
                    raise TableError('%s: unknown stage %s' % (where, stage))
                declare(stage, name, ordinal_of(parts[3] if len(parts) == 4 else None, where), where)
            elif words[0] == 'diagnostic' and len(words) == 2:
                diagnostics.append({'code': words[1], 'message': None, 'messagenum': None, 'severity': 'ERROR',
                                    'text': '', 'maps': []})
            else:
                raise TableError('%s: unrecognized line: %s' % (where, line))
            continue
        if last_shared is not None:
            if not line.startswith('\ttext '):
                raise TableError('%s: a sharedmessage takes only a text line' % where)
            last_shared[1] = line[len('\ttext '):]
            continue
        if not diagnostics:
            raise TableError('%s: a property outside a diagnostic' % where)
        current = None
        key, _, value = line.strip().partition(' ')
        block = diagnostics[-1]
        ordinal = None
        shape = {}
        message = None
        if key != 'text':
            tokens = value.split()
            value = tokens[0] if tokens else ''
            for word in tokens[1:]:
                if word.isdigit():
                    ordinal = int(word)
                elif word.startswith('message='):
                    message = word[len('message='):]
                elif word == 'related':
                    shape['related'] = True
                elif word.split('=')[0] in ('first', 'second') and word.count('=') == 1:
                    slot, _, how = word.partition('=')
                    form, _, source = how.partition(':')
                    if form not in FORMS or source not in SOURCES:
                        raise TableError('%s: %s is form:source, with a form of %s and a source of %s'
                                         % (where, slot, '/'.join(FORMS), '/'.join(SOURCES)))
                    shape[slot] = (form, source)
                else:
                    raise TableError('%s: unexpected word %s' % (where, word))
            if shape and key not in SHAPED:
                raise TableError('%s: a %s line takes no related or argument words' % (where, key))
        if key == 'message':
            block['message'] = value
            block['messagenum'] = [value, ordinal]
        elif key == 'severity':
            if value not in ('warning', 'error'):
                raise TableError('%s: severity is warning or error' % where)
            block['severity'] = value.upper()
        elif key == 'text':
            block['text'] = value
        elif key in [m[0] for m in MAPS]:
            kind = [m for m in MAPS if m[0] == key][0]
            if message is not None and len(kind) < 7:
                raise TableError('%s: a %s line names no message' % (where, key))
            if message is None and len(kind) >= 7:
                raise TableError('%s: a %s line needs message=NAME' % (where, key))
            block['maps'].append((key, value, shape, message))
            if kind[1] is not None:
                declare(kind[1], value, ordinal, where)
            elif ordinal is not None:
                raise TableError('%s: %s members take no number' % (where, key))
        else:
            raise TableError('%s: unknown property %s' % (where, key))
    return shared, members, diagnostics


def number(entries):
    """Gives every entry [name, ..., ordinal] without an ordinal the next free one, in file order."""
    used = [e[-1] for e in entries if e[-1] is not None]
    if len(set(used)) != len(used):
        raise TableError('two members share the number %d' % sorted(u for u in used if used.count(u) > 1)[0])
    following = max(used) + 1 if used else 0
    for entry in entries:
        if entry[-1] is None:
            entry[-1] = following
            following += 1


def check(shared, members, diagnostics):
    codes = [d['code'] for d in diagnostics]
    if len(set(codes)) != len(codes):
        raise TableError('a diagnostic is declared twice: %s' % sorted(c for c in codes if codes.count(c) > 1)[0])
    if not codes or codes[0] != 'NONE':
        raise TableError('the first diagnostic must be NONE')
    messages = [m[0] for m in shared]
    for d in diagnostics:
        if d['message']:
            messages.append(d['message'])
    if len(set(messages)) != len(messages):
        raise TableError('a message is declared twice: %s' % sorted(m for m in messages if messages.count(m) > 1)[0])
    if not messages or messages[0] != 'NONE' or shared[0][2] not in (None, 0):
        raise TableError('the first sharedmessage must be NONE, numbered 0')
    for stage, entries in members.items():
        names = [e[0] for e in entries]
        if not names or names[0] != 'NONE' or entries[0][2] not in (None, 0):
            raise TableError('the first %s member must be NONE, numbered 0' % stage)
    seen = {}
    for d in diagnostics:
        for kind, member, _, message in d['maps']:
            if message is not None and message not in messages:
                raise TableError('%s %s names the unknown message %s' % (kind, member, message))
            if (kind, member) in seen:
                raise TableError('%s %s maps to both %s and %s' % (kind, member, seen[(kind, member)], d['code']))
            seen[(kind, member)] = d['code']


def doc(text, indent=''):
    return ''.join('%s/// %s\n' % (indent, line) if line else '%s///\n' % indent for line in text.split('\n'))


def quote(text):
    return '"' + text.replace('\\', '\\\\').replace('"', '\\"') + '"'


GENERATED = '// Generated by tools/generate-diagnostics.py from projects/camp-compiler/diagnostics/diagnostics.def.\n// Do not edit: change the table and run the generator.\n'


def stage_file(stage, members):
    _, visibility, enum, summary = STAGES[stage]
    out = ['namespace Camp;\n\n', GENERATED, '\n']
    out.append(doc(summary.replace('/// ', '')))
    out.append('%s enum %s\n{\n' % (visibility, enum))
    for name, lines, ordinal in sorted(members[stage], key=lambda e: e[2]):
        for line in lines:
            out.append('\t///' + (' ' + line if line else '') + '\n')
        out.append('\t%s = %d,\n' % (name, ordinal))
    out.append('}\n')
    return ''.join(out)


def catalog_file(shared, diagnostics):
    out = ['namespace Camp;\n\n', GENERATED, '\n']
    out.append(doc(SERVICE_CODE_DOC))
    out.append('export enum CompilerDiagnosticCode\n{\n')
    for d in diagnostics:
        out.append('\t%s,\n' % d['code'])
    out.append('}\n\n')
    out.append(doc(SERVICE_MESSAGE_DOC))
    out.append('export enum CompilerDiagnosticMessage\n{\n')
    named = [(m[2], m[0]) for m in shared] + [(d['messagenum'][1], d['message']) for d in diagnostics if d['message']]
    for ordinal, name in sorted(named):
        out.append('\t%s = %d,\n' % (name, ordinal))
    out.append('}\n\n')
    out.append('/// The ordinal of the last `CompilerDiagnosticCode`, for the completeness check of the catalog.\n'
               'public inline uint LAST_COMPILER_DIAGNOSTIC_CODE = %d;\n\n' % (len(diagnostics) - 1))
    # Numbers from 1000 up are the explicit, sparse ranges of parallel bug-fix work, so the dense run ends below them.
    out.append('/// The ordinal of the last dense `CompilerDiagnosticMessage` (those below 1000), for the completeness check of the catalog.\n'
               'public inline uint LAST_COMPILER_DIAGNOSTIC_MESSAGE = %d;\n\n' % max(o for o, _ in named if o < 1000))
    out.append('/// Returns the catalog entry of `code`, or an entry with an empty name for a code the catalog\n'
               '/// does not know.\n')
    # Keep each generated entry switch bounded as the catalog grows.
    entries_per_switch = 256
    entry_groups = [diagnostics[start:start + entries_per_switch]
                    for start in range(0, len(diagnostics), entries_per_switch)]
    out.append('public CompilerDiagnosticEntry compilerDiagnosticEntry(CompilerDiagnosticCode code)\n{\n')
    for index in range(1, len(entry_groups)):
        out.append('\tif ((uint)code < %du)\n\t\treturn compilerDiagnosticEntryGroup%d(code);\n'
                   % (index * entries_per_switch, index - 1))
    out.append('\treturn compilerDiagnosticEntryGroup%d(code);\n}\n' % (len(entry_groups) - 1))
    for index, group in enumerate(entry_groups):
        out.append('\nCompilerDiagnosticEntry compilerDiagnosticEntryGroup%d(CompilerDiagnosticCode code)\n{\n'
                   '\tswitch (code)\n\t{\n' % index)
        for d in group:
            out.append('\t\tcase %s: return { %s, %s, %s, %s };\n' % (
                d['code'], d['message'] or 'NONE', quote(d['code']), quote(d['text']), d['severity']))
        out.append('\t\tdefault: return { NONE, "", "", ERROR };\n\t}\n}\n')
    out.append('\n/// Returns the text of a message template that has one fixed wording, or an empty string for a template\n'
               '/// whose text the caller builds.\n')
    out.append('public const char[] compilerMessageText(CompilerDiagnosticMessage message)\n{\n\tswitch (message)\n\t{\n')
    texts = [(ordinal, name, text) for (ordinal, name), text in
             [((m[2], m[0]), m[1]) for m in shared] + [((d['messagenum'][1], d['message']), d['text'])
                                                       for d in diagnostics if d['message']] if text]
    for ordinal, name, text in sorted(texts):
        out.append('\t\tcase %s: return %s;\n' % (name, quote(text)))
    out.append('\t\tdefault: return "";\n\t}\n}\n')
    return ''.join(out)


def diagnostic_maps_file(diagnostics, members, included, visibility):
    out = ['namespace Camp;\n\n', GENERATED]
    for entry in MAPS:
        key, stage, enum, function, default, summary = entry[:6]
        if key not in included:
            continue
        out.append('\n')
        out.append(doc(summary))
        out.append('%s CompilerDiagnosticCode %s(%s code)\n{\n\tswitch (code)\n\t{\n' % (visibility, function, enum))
        for d in diagnostics:
            for kind, member, _, _ in d['maps']:
                if kind == key:
                    out.append('\t\tcase %s: return %s;\n' % (member, d['code']))
        out.append('\t\tdefault: return %s;\n\t}\n}\n' % (default if '(' in default else default))
        if default == 'SEMANTIC_INVALID' and stage is not None:
            # A failure that falls to the catch-all names the stage code behind it.
            out.append('\n')
            out.append(doc('Names the member of `%s` that `%s` maps to the catch-all diagnostic.' % (enum, function)))
            out.append('%s const char[] %sName(%s code)\n{\n\tswitch (code)\n\t{\n' % (visibility, function[:-len('Code')] if function.endswith('Code') else function, enum))
            for name, lines, ordinal in sorted(members[stage], key=lambda e: e[2]):
                out.append('\t\tcase %s: return %s;\n' % (name, quote(name)))
            out.append('\t\tdefault: return "";\n\t}\n}\n')
        if len(entry) >= 7:
            messagefn, messagedefault = entry[6]
            out.append('\n')
            out.append(doc(summary.replace('service diagnostic', 'message template')))
            out.append('%s CompilerDiagnosticMessage %s(%s code)\n{\n\tswitch (code)\n\t{\n' % (visibility, messagefn, enum))
            for d in diagnostics:
                for kind, member, _, message in d['maps']:
                    if kind == key:
                        out.append('\t\tcase %s: return %s;\n' % (member, message))
            out.append('\t\tdefault: return %s;\n\t}\n}\n' % messagedefault)
        if key in SHAPED:
            out.append('\n')
            out.append(doc('Describes how a failure of `%s` reports its related location and arguments.' % enum))
            out.append('%s CompilerDiagnosticShape %s(%s code)\n{\n\tswitch (code)\n\t{\n'
                       % (visibility, function.replace('DiagnosticCode', 'DiagnosticShape'), enum))
            for d in diagnostics:
                for kind, member, shape, _ in d['maps']:
                    if kind == key and shape:
                        slots = [shape.get('first'), shape.get('second')]
                        out.append('\t\tcase %s: return { %s, %s };\n' % (
                            member, 'true' if shape.get('related') else 'false',
                            ', '.join('%s, %s' % ((FORMS[s[0]], SOURCES[s[1]]) if s else ('NONE', 'NONE'))
                                      for s in slots)))
            out.append('\t\tdefault: return { false, NONE, NONE, NONE, NONE };\n\t}\n}\n')
    return ''.join(out)


def main():
    checking = '--check' in sys.argv[1:]
    shared, members, diagnostics = parse(TABLE)
    for entries in members.values():
        number(entries)
    number(shared + [d['messagenum'] for d in diagnostics if d['messagenum']])
    check(shared, members, diagnostics)
    files = {
        CATALOG_FILE: catalog_file(shared, diagnostics),
        FRONTEND_MAPS_FILE: diagnostic_maps_file(diagnostics, members, INPUT_DIAGNOSTICS, 'public'),
        FRONTEND_TABLE: diagnostic_maps_file(diagnostics, members, FRONTEND_DIAGNOSTICS, 'public'),
        SERVICE_FILE: diagnostic_maps_file(diagnostics, members, SERVICE_DIAGNOSTICS, 'internal'),
    }
    for stage, (path, _, _, _) in STAGES.items():
        files[path] = stage_file(stage, members)
    stale = []
    for path, text in sorted(files.items()):
        full = os.path.join(MODULES, path)
        current = open(full).read() if os.path.exists(full) else None
        if current != text:
            stale.append(path)
            if not checking:
                with open(full, 'w') as handle:
                    handle.write(text)
    if checking and stale:
        sys.stderr.write('stale generated files (run tools/generate-diagnostics.py):\n  ' + '\n  '.join(stale) + '\n')
        return 1
    if not checking:
        print('generated %d files, %d diagnostics' % (len(files), len(diagnostics) - 1))
    return 0


if __name__ == '__main__':
    try:
        sys.exit(main())
    except TableError as error:
        sys.stderr.write('diagnostics.def: %s\n' % error)
        sys.exit(2)
