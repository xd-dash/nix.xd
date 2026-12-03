#!/usr/bin/env python3
"""Export a pinned Nix owner artifact to the host with a verified digest."""
import hashlib
import os
from pathlib import Path
import re
import subprocess
import tempfile

from compositions import require

STORE = re.compile(r'/nix/store/[a-z0-9]{32}-[A-Za-z0-9._+-]+')
SHA = re.compile(r'[a-f0-9]{64}')


def export_executable(runtime, flake, app, destination, expected_target):
    github = re.fullmatch(r'github:[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+/[a-f0-9]{40}(?:[?]dir=[A-Za-z0-9_./-]+)?', flake)
    staged = re.fullmatch(r'/workspaces/[A-Za-z0-9_.-]+(?:/[A-Za-z0-9_./-]+)?', flake)
    require(github or staged, 'Select a staged or exact-revision composition artifact flake')
    require(re.fullmatch(r'[a-z0-9][a-z0-9-]*', app), 'Invalid artifact app')
    output = runtime.owner('nix', 'run', '--no-write-lock-file', '--no-update-lock-file',
                           flake + '#' + app)
    fields = dict(line.split('=', 1) for line in output.splitlines()
                  if line.startswith('ARTIFACT_') and line.count('=') == 1)
    path = fields.get('ARTIFACT_STORE_PATH', '')
    digest = fields.get('ARTIFACT_SHA256', '')
    revision = fields.get('ARTIFACT_SOURCE_REV', '')
    require(STORE.fullmatch(path) and SHA.fullmatch(digest) and
            re.fullmatch(r'[a-f0-9]{40}', revision) and
            fields.get('ARTIFACT_TARGET') == expected_target,
            'Composition artifact output has invalid identity')
    destination = Path(destination)
    destination.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=destination.parent, prefix='.artifact-', delete=False) as temp:
        candidate = Path(temp.name)
    try:
        subprocess.run([*runtime.podman, 'cp', runtime.scope + ':' + path, str(candidate)],
                       check=True, env=runtime.env, stdout=subprocess.PIPE,
                       stderr=subprocess.PIPE)
        require(hashlib.sha256(candidate.read_bytes()).hexdigest() == digest,
                'Exported artifact digest differs from Nix owner')
        candidate.chmod(0o700)
        os.replace(candidate, destination)
    finally:
        candidate.unlink(missing_ok=True)
    return {'path': str(destination), 'storePath': path, 'sha256': digest,
            'sourceRevision': revision, 'target': expected_target, 'flake': flake}


def verify_archive_identity(path, identity, expected):
    """Validate a materialized archive against independently selected request pins."""
    require(isinstance(identity, dict) and identity.get('schema') == 1,
            'Unsupported artifact identity schema')
    for key in ('sourceRevision', 'compositionLibraryRevision', 'executionRevision'):
        require(re.fullmatch(r'[a-f0-9]{40}', str(identity.get(key, ''))) is not None,
                'Invalid artifact revision: ' + key)
    for key in ('sourceRevision', 'compositionLibraryRevision', 'executionRevision',
                'system', 'output', 'format'):
        require(key in expected and identity.get(key) == expected[key],
                'Artifact identity mismatch: ' + key)
    require(identity['format'] == 'docker-archive', 'Unsupported archive format')
    architectures = {'aarch64-linux': 'arm64', 'x86_64-linux': 'amd64'}
    image = identity.get('image', {})
    require(isinstance(image, dict) and identity['system'] in architectures and
            image.get('architecture') == architectures[identity['system']],
            'Artifact architecture mismatch')
    require(re.fullmatch(r'sha256:[a-f0-9]{64}', str(image.get('image_id', ''))) is not None,
            'Invalid image configuration digest')
    require(image.get('reference') == expected.get('reference') and
            isinstance(expected.get('reference'), str) and bool(expected['reference']),
            'Artifact image reference mismatch')
    require(SHA.fullmatch(str(identity.get('sha256', ''))) is not None,
            'Invalid archive digest')
    path = Path(path)
    require(path.is_file() and not path.is_symlink(), 'Expected materialized regular archive')
    with path.open('rb') as stream:
        digest = hashlib.file_digest(stream, 'sha256').hexdigest()
    require(digest == identity['sha256'], 'Archive digest differs from artifact identity')
    return image
