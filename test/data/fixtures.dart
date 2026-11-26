import 'dart:convert';
import 'dart:io';

/// Real BiciMAD snapshot around Puerta del Sol (1.5 km), taken with
/// `python3 .agents/tools/gbfs_snapshot.py` on 2026-11-26.
const fixtureDir = 'test/fixtures/gbfs/madrid-sol';

String fixtureText(String name) => File('$fixtureDir/$name').readAsStringSync();

Object? fixtureJson(String name) => jsonDecode(fixtureText(name));
