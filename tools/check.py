#!/usr/bin/env python3
"""Static checks that do not need a Mac: python3 tools/check.py (pip install tree-sitter tree-sitter-swift)."""
import json, plistlib, re, subprocess, sys
from pathlib import Path
import tree_sitter_swift
from tree_sitter import Language, Parser

root = Path(__file__).resolve().parent.parent
ios = root / 'ios'
problems = []
parser = Parser(Language(tree_sitter_swift.language()))

def walk(node):
    yield node
    for child in node.children:
        yield from walk(child)

swift = sorted(ios.rglob('*.swift'))
for file in swift:
    tree = parser.parse(file.read_bytes())
    if tree.root_node.has_error:
        lines = sorted({n.start_point[0] + 1 for n in walk(tree.root_node) if n.type == 'ERROR' or n.is_missing})
        problems.append(f'syntax: {file.relative_to(root)} lines {lines[:8]}')

tables = {}
for lang in ('en', 'hi'):
    text = (ios / f'Shieldly/Resources/{lang}.lproj/Localizable.strings').read_text()
    tables[lang] = dict(re.findall(r'^"([^"]+)" = "((?:[^"\\]|\\.)*)";$', text, re.M))
    assert len(tables[lang]) == len(text.strip().splitlines())
if tables['en'].keys() != tables['hi'].keys():
    problems.append('en/hi keys differ')

source = '\n'.join(f.read_text() for f in swift if 'Tests' not in f.name)
used = set(re.findall(r'L\("([A-Za-z0-9.]+)"[,)]', source))
used |= set(re.findall(r'"((?:safari\.status|purchase|fact|value)\.[A-Za-z]+)"', source))
codes = re.search(r'enum FindingCode[^{]*\{(.*?)\n\}', source, re.S).group(1)
used |= {f'finding.{c}' for c in re.findall(r'[a-zA-Z]+', codes.replace('case ', ''))}
for prefix, values in {
    'severity': 'info warning confirmedThreat', 'outcome': 'noWarnings warnings threatConfirmed incomplete',
    'status': 'inProgress failed cancelled', 'period': 'weekly monthly quarterly halfyearly yearly',
    'unit': 'day week month year', 'safari': 'step1 step2 step3 step4 step5',
    'consent.file': 'what why where', 'consent.device': 'what why where',
}.items():
    used |= {f'{prefix}.{v}' for v in values.split()}
# literals chosen by a ternary inside L(...)
for call in re.findall(r'\bL\(([^\n]*\?[^\n]*:[^\n]*)', source):
    used |= {m for m in re.findall(r'"([a-z]+\.[A-Za-z0-9.]+)"', call) if m.split('.')[0] in {k.split('.')[0] for k in tables['en']}
             and not m.endswith(('.circle', '.fill', '.triangle'))}
missing = sorted(used - tables['en'].keys())
unused = sorted(tables['en'].keys() - used)
if missing: problems.append(f'missing strings: {missing}')

for file in [*ios.rglob('Info.plist'), *ios.rglob('*.xcprivacy')]:
    plistlib.loads(file.read_bytes())
for file in [*ios.rglob('*.json')]:
    json.loads(file.read_text())

print(f'{len(swift)} Swift files parsed, {len(tables["en"])} strings, unused keys: {unused}')
print('\n'.join(problems) or 'All static checks passed.')
sys.exit(1 if problems else 0)
