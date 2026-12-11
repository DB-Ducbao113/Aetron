// ignore_for_file: depend_on_referenced_packages
// Tool-only parser; uses the Flutter SDK's bundled analyzer.
// Source inventory using analyzer 10.1.0 already bundled with this Flutter SDK.
// Run with --packages=<flutter>/packages/flutter_tools/.dart_tool/package_config.json.
// No product dependency or lockfile change is required.
import 'dart:convert';
import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:path/path.dart' as p;

void main(List<String> args) {
  final tracked = Process.runSync('git', ['ls-files', '-z', 'lib']);
  if (tracked.exitCode != 0) throw StateError('${tracked.stderr}');
  final paths = (tracked.stdout as String).split('\u0000')
    ..removeWhere((path) => !path.endsWith('.dart'));
  // Include new source files during an uncommitted refactor, without caches.
  for (final file in Directory(
    'lib',
  ).listSync(recursive: true).whereType<File>()) {
    final path = p.normalize(file.path);
    if (path.endsWith('.dart') && !paths.contains(path)) paths.add(path);
  }
  paths.sort();
  final files = <Map<String, Object?>>[];
  for (final path in paths) {
    // A clean refactor may delete tracked files before the commit is staged.
    // Imports pointing to deleted files are still checked by flutter analyze.
    if (!File(path).existsSync()) continue;
    final content = File(path).readAsStringSync();
    final parsed = parseString(
      content: content,
      path: path,
      throwIfDiagnostics: false,
    );
    if (parsed.errors.isNotEmpty) {
      throw StateError('Cannot inventory $path: ${parsed.errors}');
    }
    final unit = parsed.unit;
    final generated =
        path.endsWith('.g.dart') ||
        path.endsWith('.freezed.dart') ||
        content.contains('GENERATED CODE - DO NOT MODIFY BY HAND');
    final weights =
        path.contains('/data/models/deepiod_model_') &&
        path.endsWith('_weights.dart');
    final imports = <Map<String, Object?>>[];
    final functions = <Map<String, Object?>>[];
    final providers = <Map<String, Object?>>[];
    final refs = <Map<String, Object?>>[];
    final classes = <Map<String, Object?>>[];
    final tokenLines = <int>{};
    var token = unit.beginToken;
    while (!token.isEof) {
      final first = parsed.lineInfo.getLocation(token.offset).lineNumber;
      final last = parsed.lineInfo.getLocation(token.end - 1).lineNumber;
      tokenLines.addAll(List.generate(last - first + 1, (i) => first + i));
      token = token.next!;
    }
    int line(AstNode n) => parsed.lineInfo.getLocation(n.offset).lineNumber;
    String? owner(AstNode n) {
      for (var parent = n.parent; parent != null; parent = parent.parent) {
        if (parent is ClassDeclaration) return parent.name.lexeme;
        if (parent is FunctionDeclaration) return parent.name.lexeme;
        if (parent is TopLevelVariableDeclaration) {
          return parent.variables.variables.map((v) => v.name.lexeme).join(',');
        }
      }
      return null;
    }

    void walk(AstNode node) {
      if (node is UriBasedDirective) {
        final uris = <String?>[node.uri.stringValue];
        if (node is ImportDirective) {
          uris.addAll(node.configurations.map((c) => c.uri.stringValue));
        }
        if (node is ExportDirective) {
          uris.addAll(node.configurations.map((c) => c.uri.stringValue));
        }
        for (final uri in uris.whereType<String>()) {
          String? target;
          const prefix = 'package:fitness_exercise_application/';
          if (uri.startsWith(prefix)) {
            target = 'lib/${uri.substring(prefix.length)}';
          } else if (!uri.contains(':')) {
            target = p.normalize(p.join(p.dirname(path), uri));
          }
          imports.add({
            'kind': node.runtimeType.toString().replaceAll('Impl', ''),
            'uri': uri,
            'target': target,
            'line': line(node),
          });
        }
      }
      if (node is ClassDeclaration) {
        classes.add({
          'name': node.name.lexeme,
          'line': line(node),
          'lines':
              parsed.lineInfo.getLocation(node.end - 1).lineNumber -
              line(node) +
              1,
          'members': node.members.length,
          'extends': node.extendsClause?.superclass.toSource(),
          'implements': node.implementsClause?.interfaces
              .map((x) => x.toSource())
              .toList(),
        });
      }
      if (node is FunctionDeclaration || node is ClassDeclaration) {
        final metadata = node is FunctionDeclaration
            ? node.metadata
            : (node as ClassDeclaration).metadata;
        if (metadata.any(
          (a) => ['riverpod', 'Riverpod'].contains(a.name.name),
        )) {
          final name = node is FunctionDeclaration
              ? node.name.lexeme
              : (node as ClassDeclaration).name.lexeme;
          providers.add({
            'name': '${name[0].toLowerCase()}${name.substring(1)}Provider',
            'owner': name,
            'line': line(node),
            'kind': 'annotation',
            'annotation': metadata.map((x) => x.toSource()).toList(),
          });
        }
      }
      if (node is VariableDeclaration &&
          node.parent is VariableDeclarationList &&
          node.parent?.parent is TopLevelVariableDeclaration &&
          node.name.lexeme.endsWith('Provider')) {
        providers.add({
          'name': node.name.lexeme,
          'owner': node.name.lexeme,
          'line': line(node),
          'kind': 'variable',
          'initializer': node.initializer?.toSource(),
        });
      }
      if (node is MethodInvocation &&
          [
            'read',
            'watch',
            'listen',
            'invalidate',
            'refresh',
          ].contains(node.methodName.name)) {
        final targets = RegExp(r'\b\w+Provider\b')
            .allMatches(node.argumentList.toSource())
            .map((m) => m[0]!)
            .toSet()
            .toList();
        if (targets.isNotEmpty) {
          refs.add({
            'owner': owner(node),
            'method': node.methodName.name,
            'targetExpression': node.target?.toSource(),
            'providers': targets,
            'line': line(node),
          });
        }
      }
      FunctionBody? body;
      FormalParameterList? params;
      String? name;
      if (node is MethodDeclaration) {
        body = node.body;
        params = node.parameters;
        name = node.name.lexeme;
      }
      if (node is FunctionDeclaration) {
        body = node.functionExpression.body;
        params = node.functionExpression.parameters;
        name = node.name.lexeme;
      }
      if (node is ConstructorDeclaration) {
        body = node.body;
        params = node.parameters;
        name = node.name?.lexeme ?? 'new';
      }
      if (body != null) {
        var decisions = 0;
        var maxNesting = 0;
        var nestingWeightedBranches = 0;
        void measure(AstNode n, int depth) {
          if (n != body &&
              (n is FunctionExpression || n is FunctionDeclaration)) {
            return;
          }
          final control =
              n is IfStatement ||
              n is ForStatement ||
              n is WhileStatement ||
              n is DoStatement ||
              n is CatchClause ||
              n is ConditionalExpression ||
              n is SwitchStatement;
          final branch =
              (control && n is! SwitchStatement) ||
              n is SwitchCase ||
              (n is BinaryExpression &&
                  ['&&', '||', '??'].contains(n.operator.lexeme));
          if (branch) decisions++;
          if (control) nestingWeightedBranches += 1 + depth;
          final next = depth + (control ? 1 : 0);
          if (next > maxNesting) maxNesting = next;
          for (final child in n.childEntities.whereType<AstNode>()) {
            measure(child, next);
          }
        }

        measure(body, 0);
        functions.add({
          'name': name,
          'owner': owner(node),
          'line': line(node),
          'bodyLines':
              parsed.lineInfo.getLocation(body.end - 1).lineNumber -
              line(body) +
              1,
          'parameters': params?.parameters.length ?? 0,
          'boolParameters':
              params?.parameters
                  .where((x) => RegExp(r'\bbool\??\b').hasMatch(x.toSource()))
                  .length ??
              0,
          'decisionComplexity': 1 + decisions,
          'maxControlNesting': maxNesting,
          'nestingWeightedBranches': nestingWeightedBranches,
        });
      }
      for (final child in node.childEntities.whereType<AstNode>()) {
        walk(child);
      }
    }

    walk(unit);
    files.add({
      'path': path,
      'generated': generated,
      'modelWeights': weights,
      'lines': content.split('\n').length,
      'tokenLines': tokenLines.length,
      'parseErrors': parsed.errors.map((e) => e.toString()).toList(),
      'imports': imports,
      'classes': classes,
      'functions': functions,
      'providers': providers,
      'providerReferences': refs,
    });
  }
  stdout.writeln(
    const JsonEncoder.withIndent('  ').convert({
      'schema': 1,
      'analyzer': args.isNotEmpty
          ? args.first
          : 'unrecorded; use run_checks.py',
      'files': files,
    }),
  );
}
