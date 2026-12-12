"""Check actual Dart directives from source_inventory.dart, not folder labels.

The import graph includes exports, parts and conditional alternatives. This is a
conservative source graph; reachability is not proof of runtime execution or dead
code. Provider references include reads/actions; they are not all creation edges.
"""
import argparse
from collections import Counter
import json
import re
from pathlib import Path


EXCEPTIONS = json.loads(Path(__file__).with_name('boundary_exceptions.json').read_text())
SHARED_FEATURE_EDGES = {tuple(edge) for edge in EXCEPTIONS['sharedFeatureEdges']['edges']}


WEIGHT_IMPORTS = {
    ('lib/features/iod/domain/services/deepiod_framework_classifier.dart', f'lib/features/iod/data/models/deepiod_model_{model}_weights.dart')
    for model in ('a', 'b', 'c')
} | {
    ('lib/features/iod/domain/services/deepiod_neural_classifier.dart', f'lib/features/iod/data/models/deepiod_model_{model}_weights.dart')
    for model in ('c_mobile', 'c')
}


def strongly_connected(graph):
    indices, low, stack, active, components = {}, {}, [], set(), []

    def enter(node):
        indices[node] = low[node] = len(indices)
        stack.append(node)
        active.add(node)
        return iter(sorted(graph.get(node, ())))

    for node in sorted(graph):
        if node not in indices:
            frames = [(node, enter(node))]
            while frames:
                current, children = frames[-1]
                child = next(children, None)
                if child is not None:
                    if child not in indices:
                        frames.append((child, enter(child)))
                    elif child in active:
                        low[current] = min(low[current], indices[child])
                    continue
                frames.pop()
                if frames:
                    parent = frames[-1][0]
                    low[parent] = min(low[parent], low[current])
                if low[current] == indices[current]:
                    component = []
                    while True:
                        member = stack.pop()
                        active.remove(member)
                        component.append(member)
                        if member == current:
                            break
                    if len(component) > 1 or current in graph.get(current, ()):
                        components.append(sorted(component))
    return sorted(components)


def graph_for(files):
    return {f['path']: {edge['target'] for edge in f['imports'] if edge.get('target') and edge['kind'] != 'PartOfDirective'} for f in files}


def provider_graph(files):
    owners, declarations, edges = {}, [], []
    for file in files:
        if file.get('generated'):
            continue
        for declaration in file.get('providers', []):
            name = declaration['name']
            declarations.append(dict(declaration, path=file['path']))
            owners.setdefault((file['path'], declaration['owner']), set()).add(name)
            for cls in file.get('classes', []):
                if re.search(r'\b' + re.escape(cls['name']) + r'\s*\(', declaration.get('initializer') or ''):
                    owners.setdefault((file['path'], cls['name']), set()).add(name)
    for file in files:
        if file.get('generated'):
            continue
        for ref in file.get('providerReferences', []):
            if ref['method'] not in ('read', 'watch'):
                continue
            for source in owners.get((file['path'], ref['owner']), ()):
                for target in ref['providers']:
                    edges.append({'from': source, 'to': target, 'method': ref['method'], 'path': file['path'], 'line': ref['line']})
    return declarations, edges


def violations(files):
    problems = []
    for file in files:
        if file.get('parseErrors'):
            problems.append(f"Parse errors: {file['path']}")
        for edge in file['imports']:
            source, target = file['path'], edge.get('target')
            if not target:
                continue
            if '/domain/' in source:
                if '/presentation/' in target or '/providers/' in target:
                    problems.append(f'Domain depends on presentation/composition: {source} → {target}')
                if '/data/' in target and (source, target) not in WEIGHT_IMPORTS:
                    problems.append(f'Domain depends on infrastructure: {source} → {target}')
            if source.startswith('lib/core/') and '/presentation/' in target:
                problems.append(f'Core depends on a feature screen/provider: {source} → {target}')
            if source.startswith('lib/shared/') and target.startswith('lib/features/') and (source, target) not in SHARED_FEATURE_EDGES:
                problems.append(f'Shared UI depends on a feature: {source} → {target}')
    graph = graph_for(files)
    for component in strongly_connected(graph):
        problems.append('Import cycle: ' + ' → '.join(component))
    declarations, edges = provider_graph(files)
    for name, count in Counter(d['name'] for d in declarations).items():
        if count > 1:
            problems.append(f'Duplicate provider name requires explicit review: {name}')
    provider_dependencies = {}
    for edge in edges:
        provider_dependencies.setdefault(edge['from'], set()).add(edge['to'])
    for component in strongly_connected(provider_dependencies):
        problems.append('Static provider-reference cycle: ' + ' → '.join(component))
    return problems


def module(path):
    bits = path.split('/')
    return '/'.join(bits[1:3]) if bits[1] == 'features' else bits[1]


def summarize(document):
    files = document['files']
    handwritten = [f for f in files if not f['generated'] and not f['modelWeights']]
    functions = [dict(fn, path=f['path']) for f in handwritten for fn in f['functions']]
    graph = graph_for(files)
    reached, pending = set(), ['lib/main.dart']
    while pending:
        current = pending.pop()
        if current in reached:
            continue
        reached.add(current)
        pending.extend(graph.get(current, ()))
    module_edges = Counter((module(source), module(target)) for source, targets in graph.items() for target in targets if module(source) != module(target))
    return {
        'dartFiles': len(files), 'generatedFiles': sum(f['generated'] for f in files),
        'weightTables': sum(f['modelWeights'] for f in files), 'handwrittenMeasuredFiles': len(handwritten),
        'tokenLines': sum(f['tokenLines'] for f in handwritten), 'functions': len(functions),
        'classes': sum(len(f['classes']) for f in handwritten),
        'providerDeclarations': sum(len(f['providers']) for f in handwritten),
        'providerReferences': sum(len(f['providerReferences']) for f in handwritten),
        'internalDirectiveEdges': sum(len(v) for v in graph.values()),
        'importCycles': strongly_connected(graph),
        'unreachedFromMain': sorted(set(graph) - reached),
        'moduleEdges': [{'from': a, 'to': b, 'edges': n} for (a, b), n in sorted(module_edges.items())],
        'largestBodies': sorted(functions, key=lambda f: (-f['bodyLines'], f['path'], f['line']))[:15],
        'largestDecisionComplexity': sorted(functions, key=lambda f: (-f['decisionComplexity'], f['path'], f['line']))[:15],
        'longestParameterLists': sorted(functions, key=lambda f: (-f['parameters'], f['path'], f['line']))[:10],
        'violations': violations(files),
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('inventory', type=Path)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    document = json.loads(args.inventory.read_text())
    summary = summarize(document)
    args.output.mkdir(parents=True, exist_ok=True)
    (args.output / 'metrics.json').write_text(json.dumps(summary, indent=2) + '\n')
    # A lossless node/edge and provider-reference artifact, with source lines.
    graph = [{'path': f['path'], 'imports': f['imports'], 'providers': [{k:v for k,v in p.items() if k != 'initializer'} for p in f['providers']], 'providerReferences': f['providerReferences']} for f in document['files']]
    (args.output / 'dependency_graph.json').write_text(json.dumps(graph, indent=2) + '\n')
    declarations, provider_edges = provider_graph(document['files'])
    provider_inventory = {'declarations': [{k:v for k,v in d.items() if k != 'initializer'} for d in declarations], 'mappedReadWatchEdges': provider_edges, 'scope': 'Syntactic references, including action reads; dynamic dependencies require runtime tests. All unmapped widget/action references remain in dependency_graph.json.'}
    (args.output / 'provider_graph.json').write_text(json.dumps(provider_inventory, indent=2) + '\n')
    names_provider = {name: f'p{i}' for i, name in enumerate(sorted({d['name'] for d in declarations} | {e['to'] for e in provider_edges}))}
    provider_mermaid = ['%% Syntactic provider read/watch references; not a dynamic runtime trace.', 'flowchart LR']
    provider_mermaid += [f'  {identifier}["{name}"]' for name, identifier in names_provider.items()]
    provider_mermaid += sorted({f'  {names_provider[e["from"]]} --> {names_provider[e["to"]]}' for e in provider_edges})
    (args.output / 'provider_dependencies.mmd').write_text('\n'.join(provider_mermaid) + '\n')
    modules = sorted({module(f['path']) for f in document['files']})
    names = {name: f'm{i}' for i, name in enumerate(modules)}
    mermaid = ['%% Generated from imports/exports/parts; arrows mean source depends on target.', 'flowchart LR']
    mermaid += [f'  {names[m]}["{m}"]' for m in modules]
    mermaid += [f'  {names[e["from"]]} -->|{e["edges"]}| {names[e["to"]]}' for e in summary['moduleEdges']]
    (args.output / 'module_dependencies.mmd').write_text('\n'.join(mermaid) + '\n')
    for problem in summary['violations']:
        print(problem)
    print(f"Files={summary['dartFiles']}; handwritten={summary['handwrittenMeasuredFiles']}; cycles={len(summary['importCycles'])}; violations={len(summary['violations'])}")
    return bool(summary['violations'])


if __name__ == '__main__':
    raise SystemExit(main())
