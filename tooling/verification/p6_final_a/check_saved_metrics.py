#!/usr/bin/env python3
"""Check the final P6 experiment's saved rows without calling app formulas."""

import argparse
from decimal import Decimal, ROUND_HALF_UP
import hashlib
import json
from pathlib import Path
import re


# Frozen fixture inputs and policy outputs. Speed, pace and energy are derived
# below, independently of oracle_speed_kmh and oracle_kcal in the Dart trace.
GPS_CASES = {
    'walk999': (999, 0, '1.25', '100', '17190', '3.8'),
    'walk1900': (1900, 1100, '3.016266', '100', '17200', '4.8'),
    'run999': (999, 0, '6.4', '100', '12135', '23'),
    'run1900': (1900, 0, '5.945632', '100', '12070', '11'),
    'cycle999': (999, 0, '9.4', '120', '01060', '16.8'),
    'cycle1900': (1900, 0, '14.439392', '100', '01050', '12'),
    'walk2000': (2000, 0, '2.68224', '100', '17190', '3.8'),
}
ALL_IDS = {*GPS_CASES, 'mixed-partial', 'indoor-partial', 'missing',
           'confirmed-zero', 'legacy', 'contradictory-partition'}
PINS = {
    'runtime': '6579d87ca5a98b16307905926d09b44c44c75d19',
    'supervisor': '9d2e559c008048c80703bb9621b74fa7d7303efc',
    'fixture': '71f553a4eb4e3e3fadfa9ce0068b12dfe7cd101e',
    'adapter': '6b28356e78fcd68ea4dd2c99a3781ded1f21ec3f',
}
FIXTURE_HASHES = {
    'original_dart': 'b86e6ccdb5ed2cebd197d4ca8069c6d8bfecae3731695aa3af95fa317d44f17e',
    'owned_dart': '66cbb46072e7f70bfeb41ba157039ae8a83ace9db3411dfe5189e67530bad841',
    'both_deno': '553b5b38c1a86987ff87fa94f4bdc7e87545c08ff9ee779688d1b190f120962c',
    'published_adapter': 'd07e2d22697ad106dc2417024a17219baace80e3c3350bcbdec02b28aba6d6eb',
}


def sha(file):
    return hashlib.sha256(file.read_bytes()).hexdigest()


def near(actual, target):
    assert abs(Decimal(str(actual)) - Decimal(target)) <= Decimal('1e-9'), (actual, target)


def split_rows(folder):
    client = {r['id']: r['row'] for r in json.loads((folder / 'client.json').read_bytes())}
    worker = json.loads((folder / 'worker.json').read_bytes())
    assert set(client) == set(worker) == ALL_IDS
    return client, worker


def coverage(row, is_worker):
    container = row['route_match_metrics_json' if is_worker else 'client_research_result_json']
    return (container or {}).get('coverage')


def assert_unavailable(row, record):
    assert row['calories_kcal'] == 0
    assert record['energy_basis'] == 'unavailable'
    assert record['met_code_used'] is None and record['met_value_used'] is None
    assert [record['metric_availability'][k] for k in ('calories', 'moving_speed', 'moving_pace')] == ['unavailable'] * 3


def check_saved(arms):
    evidence = []
    for name, (elapsed, pause, meters, weight, code, met) in GPS_CASES.items():
        meters, weight, met = map(Decimal, (meters, weight, met))
        speed = 3600 * meters / elapsed
        pace = Decimal(elapsed) / meters
        kcal = met * weight * elapsed / 3_600_000
        rounded_energy = int(kcal.quantize(Decimal('1'), rounding=ROUND_HALF_UP))
        rounded_speed = speed.quantize(Decimal('.01'), rounding=ROUND_HALF_UP)
        for arm, (client, worker) in arms.items():
            for is_worker, rows in ((False, client), (True, worker)):
                row = rows[name]
                record = coverage(row, is_worker)
                near(row['distance_km'], meters / 1000)
                near(row['avg_speed_kmh'], rounded_speed if is_worker else speed)
                assert row['duration_sec'] == row['moving_time_sec'] == elapsed // 1000
                assert [record[k] for k in ('elapsed_active_ms', 'manual_paused_ms', 'supported_moving_ms', 'confirmed_stationary_ms', 'unknown_active_ms')] == [elapsed, pause, elapsed, 0, 0]
                assert record['weight_kg_used'] == float(weight)
                assert record['weight_provenance'] == 'user_profile'
                assert record['metric_availability']['avg_speed'] == 'available'
                assert record['metric_availability']['avg_pace'] == 'available'
                if arm == 'original':
                    assert_unavailable(row, record)
                    assert record['distance_time_alignment'] == 'unaligned_partial_or_aggregate'
                else:
                    assert row['calories_kcal'] == rounded_energy
                    assert record['distance_time_alignment'] == 'aligned_gps_edges'
                    assert record['met_code_used'] == code and record['met_value_used'] == float(met)
                    assert [record['metric_availability'][k] for k in ('calories', 'moving_speed', 'moving_pace')] == ['available'] * 3
                if is_worker:
                    audit = row['route_match_metrics_json']
                    assert audit['client_scientific_reconciliation']['reason'] == 'client_recording_distance_preserved'
                    assert audit['energy_provenance'] == ('unavailable' if arm == 'original' else 'client_aligned_gps_support_unreplayed')
            assert client[name]['distance_km'] == worker[name]['distance_km']
            assert client[name]['steps'] == worker[name]['steps'] == 0
        evidence.append({
            'case': name, 'elapsed_ms': elapsed, 'paused_ms': pause, 'meters': float(meters),
            'expected_speed_kmh': float(speed), 'expected_worker_speed_kmh': float(rounded_speed),
            'expected_pace_sec_per_km': float(pace), 'owned_met_code': code,
            'owned_met': float(met), 'owned_unrounded_kcal': float(kcal),
            'owned_rounded_kcal': rounded_energy,
            'unowned': 'both persisted/readback paths have unavailable energy and moving rates with zero compatibility kcal',
        })

    for client, worker in arms.values():
        for name, km, rate, elapsed, supported, reason in (
            ('mixed-partial', '.010', '9', 4000, 2000, 'client_recording_distance_preserved'),
            ('indoor-partial', '.012', '7.2', 6000, 3000, 'indoor_client_distance_unreplayed'),
            ('missing', '0', '0', 1900, 0, 'client_recording_distance_preserved'),
        ):
            for is_worker, rows in ((False, client), (True, worker)):
                row = rows[name]
                record = coverage(row, is_worker)
                assert_unavailable(row, record)
                near(row['distance_km'], km)
                near(row['avg_speed_kmh'], rate)
                assert (record['elapsed_active_ms'], record['supported_moving_ms'], record['unknown_active_ms']) == (elapsed, supported, elapsed - supported)
                assert record['metric_availability']['avg_speed'] == ('unavailable' if name == 'missing' else 'partial_estimate')
            assert worker[name]['route_match_metrics_json']['client_scientific_reconciliation']['reason'] == reason
        for is_worker, rows in ((False, client), (True, worker)):
            row = rows['confirmed-zero']
            record = coverage(row, is_worker)
            assert row['calories_kcal'] == row['distance_km'] == 0
            assert record['moving_availability'] == 'confirmed_zero'
            assert record['metric_availability']['calories'] == 'available'
            assert record['metric_availability']['moving_speed'] == record['metric_availability']['moving_pace'] == 'unavailable'
            assert record['confirmed_stationary_ms'] == 1900
            legacy = rows['legacy']
            assert coverage(legacy, is_worker) is None
            assert (legacy['duration_sec'], legacy['moving_time_sec'], legacy['calories_kcal']) == (2, 2, 17)
            near(legacy['distance_km'], '.00268224')
            near(legacy['avg_speed_kmh'], '4.83' if is_worker else '4.828032')
        malformed = worker['contradictory-partition']
        audit = malformed['route_match_metrics_json']
        assert audit['client_coverage_status'] == 'malformed'
        assert audit['client_coverage_errors'] == ['partition_sum_mismatch']
        assert coverage(malformed, True) is None
        assert malformed['avg_speed_kmh'] == malformed['calories_kcal'] == 0
        near(malformed['distance_km'], '.00268224')
    return evidence


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('logs', type=Path)
    cli.add_argument('output', type=Path)
    args = cli.parse_args()
    data = {'pins': PINS, 'fixture_sha256': FIXTURE_HASHES, 'commands': {}, 'cases': []}
    arms = {}
    for arm, expectations in {'original': ((19, 7), (48, 4), (1, 0)),
                              'owned': ((26, 0), (52, 0), (1, 0))}.items():
        folder = args.logs / arm
        hashes = (folder / 'inputs.sha256').read_text().splitlines()
        assert hashes[0].split()[0] == FIXTURE_HASHES[f'{arm}_dart']
        assert hashes[1].split()[0] == FIXTURE_HASHES['both_deno']
        commands = {}
        for name, (passed, failed) in zip(('flutter', 'deno', 'view'), expectations):
            log = (folder / f'{name}.log').read_text()
            exit_code = int((folder / f'{name}.exit').read_text())
            assert exit_code == int(failed > 0)
            pattern = (rf'{passed} passed \| {failed} failed' if name == 'deno' else
                       rf'\+{passed} -{failed}: Some tests failed' if failed else rf'\+{passed}: All tests passed')
            assert re.search(pattern, log)
            commands[name] = {'pass': passed, 'fail': failed, 'exit': exit_code, 'sha256': sha(folder / f'{name}.log')}
        commands['traces'] = {name: sha(folder / name) for name in ('client.json', 'worker.json')}
        data['commands'][arm] = commands
        arms[arm] = split_rows(folder)
    data['cases'] = check_saved(arms)
    data['other_asserted_controls'] = ['mixed-partial', 'indoor-partial', 'missing', 'confirmed-zero', 'legacy', 'contradictory-partition']
    data['separate_saved_output_assertion_pairs'] = len(ALL_IDS)
    args.output.write_text(json.dumps(data, indent=2) + '\n')
    print(f'{len(ALL_IDS)}/13 paired saved-output cases verified independently')


if __name__ == '__main__':
    main()
