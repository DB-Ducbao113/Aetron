import unittest
from check_boundaries import graph_for, strongly_connected, violations, NAVIGATION_EDGES, NAVIGATION_NODES


def file(path, *targets):
    return {'path': path, 'imports': [{'kind': 'ImportDirective', 'target': t} for t in targets], 'parseErrors': []}


class ArchitectureCheckTests(unittest.TestCase):
    def test_cycle_negative_control(self):
        files = [file('lib/a.dart', 'lib/b.dart'), file('lib/b.dart', 'lib/a.dart')]
        self.assertEqual(strongly_connected(graph_for(files)), [['lib/a.dart', 'lib/b.dart']])
        self.assertIn('Import cycle:', violations(files)[0])

    def test_domain_presentation_negative_control(self):
        self.assertIn('Domain depends on presentation', violations([file('lib/features/workout/domain/a.dart', 'lib/features/workout/presentation/b.dart')])[0])

    def test_new_infrastructure_dependency_negative_control(self):
        self.assertIn('Domain depends on infrastructure', violations([file('lib/features/workout/domain/a.dart', 'lib/features/workout/data/b.dart')])[0])

    def test_documented_pinned_weight_exception_is_specific(self):
        files = [file('lib/features/iod/domain/services/deepiod_neural_classifier.dart', 'lib/features/iod/data/models/deepiod_model_c_weights.dart')]
        self.assertEqual(violations(files), [])
        files[0]['imports'][0]['target'] = 'lib/features/iod/data/repositories/other.dart'
        self.assertTrue(violations(files))

    def test_core_to_screen_negative_control(self):
        self.assertIn('Core depends on', violations([file('lib/core/a.dart', 'lib/features/auth/presentation/a.dart')])[0])

    def test_shared_to_feature_negative_control(self):
        self.assertIn('Shared UI depends', violations([file('lib/shared/a.dart', 'lib/features/auth/domain/a.dart')])[0])

    def test_leaf_graph_passes(self):
        files = [file('lib/a.dart', 'lib/b.dart'), file('lib/b.dart')]
        self.assertEqual(violations(files), [])

    def test_parts_do_not_create_false_cycle(self):
        files = [file('lib/a.dart', 'lib/a.g.dart'), file('lib/a.g.dart', 'lib/a.dart')]
        files[1]['imports'][0]['kind'] = 'PartOfDirective'
        self.assertEqual(strongly_connected(graph_for(files)), [])

    def test_navigation_exception_rejects_new_edges_within_cycle(self):
        files = [file(node, *(target for source, target in NAVIGATION_EDGES if source == node)) for node in sorted(NAVIGATION_NODES)]
        self.assertEqual(violations(files), [])
        first = files[0]
        target = next(node for node in sorted(NAVIGATION_NODES) if node != first['path'] and (first['path'], node) not in NAVIGATION_EDGES)
        first['imports'].append({'kind': 'ImportDirective', 'target': target})
        self.assertTrue(violations(files))

    def test_navigation_exception_rejects_new_cycle_node(self):
        files = [file(node, *(target for source, target in NAVIGATION_EDGES if source == node)) for node in sorted(NAVIGATION_NODES)]
        node = files[0]['path']
        files[0]['imports'].append({'kind': 'ImportDirective', 'target': 'lib/new_screen.dart'})
        files.append(file('lib/new_screen.dart', node))
        self.assertTrue(violations(files))

    def test_shared_adapter_exception_is_specific(self):
        source = 'lib/shared/formatters/workout_formatters.dart'
        self.assertEqual(violations([file(source, 'lib/features/workout/domain/entities/workout_session.dart')]), [])
        self.assertTrue(violations([file(source, 'lib/features/workout/data/local/local_db.dart')]))

    def test_provider_reference_cycle_negative_control(self):
        files = [file('lib/a.dart')]
        files[0]['providers'] = [{'name': 'aProvider', 'owner': 'a'}, {'name': 'bProvider', 'owner': 'b'}]
        files[0]['providerReferences'] = [
            {'owner': 'a', 'providers': ['bProvider'], 'method': 'watch', 'line': 1},
            {'owner': 'b', 'providers': ['aProvider'], 'method': 'read', 'line': 2},
        ]
        self.assertIn('Static provider-reference cycle', violations(files)[0])

    def test_duplicate_provider_negative_control(self):
        files = [file('lib/a.dart'), file('lib/b.dart')]
        for entry in files:
            entry['providers'] = [{'name': 'aProvider', 'owner': 'a'}]
        self.assertIn('Duplicate provider name', violations(files)[0])

    def test_parse_error_blocks_claim(self):
        files = [file('lib/a.dart')]
        files[0]['parseErrors'] = ['syntax']
        self.assertIn('Parse errors', violations(files)[0])


if __name__ == '__main__':
    unittest.main()
