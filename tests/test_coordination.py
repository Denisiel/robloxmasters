"""Integration tests use a disposable bare remote; no real developer status is written."""
import contextlib
import importlib.util
import io
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

SOURCE = Path(__file__).resolve().parents[1] / 'tools' / 'coordination.py'

class CoordinationTest(unittest.TestCase):
 def setUp(self):
  self.tmp = tempfile.TemporaryDirectory(prefix='coord-test-')
  self.addCleanup(self.tmp.cleanup)
  self.base = Path(self.tmp.name)
  self.remote = self.base / 'remote.git'
  self.repo = self.base / 'client'
  self.g(self.base, 'init', '--bare', str(self.remote))
  self.g(self.remote, 'config', 'uploadpack.allowFilter', 'true')
  self.g(self.remote, 'config', 'uploadpack.allowAnySHA1InWant', 'true')
  self.g(self.base, 'init', '-b', 'coordination', str(self.repo))
  self.g(self.repo, 'config', 'user.name', 'Test')
  self.g(self.repo, 'config', 'user.email', 'test@example.invalid')
  d = self.repo / 'docs/coordination'; d.mkdir(parents=True)
  (d / 'LOCKS.json').write_text('[]')
  (self.repo / 'assets').mkdir()
  (self.repo / 'assets/large.bin').write_bytes(b'asset' * 100000)
  self.g(self.repo, 'add', '.'); self.g(self.repo, 'commit', '-m', 'fixture')
  self.g(self.repo, 'remote', 'add', 'origin', self.remote.as_uri())
  self.g(self.repo, 'push', 'origin', 'coordination')
  self.g(self.repo, 'push', 'origin', 'HEAD:feature/test')
  self.commit = self.g(self.repo, 'rev-parse', 'HEAD')
  spec = importlib.util.spec_from_file_location('coord_test_subject', SOURCE)
  self.m = importlib.util.module_from_spec(spec); spec.loader.exec_module(self.m)
  self.m.__file__ = str(self.repo / 'tools/coordination.py')
  self.original_git = self.m.git
  self.checkouts = 0
 def g(self, root, *args):
  return subprocess.check_output(['git', '-C', str(root), *args], stderr=subprocess.STDOUT, text=True).strip()
 def call(self, action, task='A', owner='Denisiel', paths=None, extra=()):
  args = ['coordination.py', action, '--owner', owner, '--task', task, '--branch', 'feature/test', '--text', 'test']
  if paths: args += ['--paths', *paths]
  args += list(extra)
  with patch.object(sys, 'argv', args), contextlib.redirect_stdout(io.StringIO()): self.m.main()
 def inspect_git(self, root, *args):
  result = self.original_git(root, *args)
  if args == ('checkout', 'coordination'):
   self.assertFalse((Path(root) / 'assets').exists())
   self.assertTrue((Path(root) / 'docs/coordination/LOCKS.json').exists())
   self.assertEqual(self.g(root, 'config', 'remote.origin.partialclonefilter'), 'blob:none')
   self.checkouts += 1
  return result
 def locks(self):
  return json.loads(self.g(self.remote, 'show', 'coordination:docs/coordination/LOCKS.json'))
 def test_lifecycle_and_conflicts(self):
  with patch.object(self.m, 'git', self.inspect_git):
   self.call('status')
   self.call('reserve', paths=['src/Client'], extra=['--systems', 'movement'])
   with self.assertRaises(ValueError): self.call('reserve', task='B', owner='ivansava0910-lang', paths=['src/Client/Main.luau'])
   with self.assertRaises(ValueError): self.call('reserve', task='B', owner='ivansava0910-lang', paths=['other'], extra=['--systems', 'movement'])
   self.call('progress')
   self.call('message', extra=['--to', 'ivansava0910-lang', '--kind', 'request'])
   messages = self.g(self.remote, 'ls-tree', '-r', '--name-only', 'coordination', 'docs/coordination/messages')
   self.assertTrue(messages.endswith('.md'))
   with self.assertRaises(subprocess.CalledProcessError): self.call('complete', extra=['--commit', '0'*40, '--handoff', 'review'])
   self.assertEqual(len(self.locks()), 1)
   self.call('complete', extra=['--commit', self.commit, '--handoff', 'review'])
   self.assertEqual(self.locks(), [])
  self.assertGreater(self.checkouts, 5)
 def race(self, conflict):
  fired = False; rejected = 0
  def racing_git(root, *args):
   nonlocal fired, rejected
   if args == ('push', 'origin', 'HEAD:coordination') and not fired:
    fired = True
    with patch.object(self.m, 'git', self.inspect_git):
     self.call('reserve', task='B', owner='ivansava0910-lang', paths=['src' if conflict else 'other'])
   try: return self.inspect_git(root, *args)
   except subprocess.CalledProcessError:
    if args == ('push', 'origin', 'HEAD:coordination'): rejected += 1
    raise
  with patch.object(self.m, 'git', racing_git):
   if conflict:
    with self.assertRaises(ValueError): self.call('reserve', paths=['src/A'])
   else: self.call('reserve', paths=['src/A'])
  self.assertEqual(rejected, 1)
  self.assertEqual({x['task'] for x in self.locks()}, {'B'} if conflict else {'A','B'})
 def test_rejected_push_retries(self): self.race(False)
 def test_rejected_push_rechecks_conflicts(self): self.race(True)

if __name__ == '__main__': unittest.main()
