import assert from 'node:assert/strict';
import test from 'node:test';
import {
  compareVersions,
  createReleasePlan,
  extractChangelogSection,
  parseManifest,
  parseVersion,
  validateReleaseOrder,
} from './release-manifest.mjs';

test('parseVersion parses stable, alpha, and beta versions', () => {
  assert.deepEqual(parseVersion('1.0.0'), {
    value: '1.0.0',
    base: '1.0.0',
    numbers: [1, 0, 0],
    channel: 'stable',
    sequence: null,
    prerelease: false,
  });

  assert.deepEqual(parseVersion('1.2.3-alpha.1'), {
    value: '1.2.3-alpha.1',
    base: '1.2.3',
    numbers: [1, 2, 3],
    channel: 'alpha',
    sequence: 1,
    prerelease: true,
  });

  assert.deepEqual(parseVersion('0.1.0-beta.2'), {
    value: '0.1.0-beta.2',
    base: '0.1.0',
    numbers: [0, 1, 0],
    channel: 'beta',
    sequence: 2,
    prerelease: true,
  });
});

test('parseVersion rejects invalid formats', () => {
  for (const bad of ['', 'v1.0.0', '1.0', '01.0.0', '1.0.0-rc.1', '1.0.0-alpha.0', '1.0.0-beta']) {
    assert.throws(() => parseVersion(bad), /version must match/);
  }
});

test('parseManifest validates JSON shape and keys', () => {
  const parsed = parseManifest(JSON.stringify({ version: '1.0.0', release: true }));
  assert.equal(parsed.release, true);
  assert.equal(parsed.version.value, '1.0.0');

  assert.throws(() => parseManifest('{invalid'), /valid JSON/);
  assert.throws(() => parseManifest('[]'), /JSON object/);
  assert.throws(() => parseManifest('null'), /JSON object/);
  assert.throws(() => parseManifest('{"version":"1.0.0"}'), /exactly "version" and "release"/);
  assert.throws(() => parseManifest('{"version":"1.0.0","release":true,"extra":1}'), /exactly "version" and "release"/);
  assert.throws(() => parseManifest('{"version":"1.0.0","release":"yes"}'), /boolean/);
});

test('extractChangelogSection extracts section and rejects invalid entries', () => {
  const changelog = `# Changelog

## [1.1.0] - 2026-12-30

### Added
- Feature B.

## [1.0.0] - 2026-12-28

### Added
- Feature A.
`;

  assert.equal(extractChangelogSection(changelog, '1.0.0'), '### Added\n- Feature A.');
  assert.equal(extractChangelogSection(changelog, '1.1.0'), '### Added\n- Feature B.');
  assert.equal(extractChangelogSection(changelog.replace(/\n/g, '\r\n'), '1.0.0'), '### Added\n- Feature A.');
  assert.throws(() => extractChangelogSection(changelog, '2.0.0'), /exactly one/);
  assert.throws(() => extractChangelogSection(`${changelog}\n## [1.0.0] - 2026-12-29\n- Dup`, '1.0.0'), /exactly one/);
  assert.throws(() => extractChangelogSection('## [1.0.0] - 2026-12-28\n\n## [0.9.0] - 2026-12-01\n- Old', '1.0.0'), /must not be empty/);
  assert.throws(() => extractChangelogSection('## [1.0.0] - 2026-02-30\n- Bad date', '1.0.0'), /invalid/);
});

test('compareVersions and validateReleaseOrder enforce strict monotonic order', () => {
  assert.equal(compareVersions('1.0.0-alpha.1', '1.0.0-alpha.2'), -1);
  assert.equal(compareVersions('1.0.0-alpha.2', '1.0.0-alpha.10'), -1);
  assert.equal(compareVersions('1.0.0-alpha.9', '1.0.0-beta.1'), -1);
  assert.equal(compareVersions('1.0.0-beta.2', '1.0.0'), -1);
  assert.equal(compareVersions('1.0.0', '1.0.1-alpha.1'), -1);
  assert.equal(compareVersions('1.0.0', '1.0.0'), 0);

  assert.doesNotThrow(() => validateReleaseOrder(parseVersion('1.0.0'), []));
  assert.doesNotThrow(() => validateReleaseOrder(parseVersion('1.0.1'), ['v1.0.0', '0.9.0', 'not-a-version']));
  assert.throws(() => validateReleaseOrder(parseVersion('1.0.0'), ['v1.0.0']), /must be newer/);
  assert.throws(() => validateReleaseOrder(parseVersion('1.0.0-beta.1'), ['v1.0.0']), /must be newer/);
});

test('createReleasePlan handles release false and true', () => {
  const skipped = createReleasePlan({
    manifestSource: JSON.stringify({ version: '1.0.0', release: false }),
    changelogSource: '',
    publishedTags: ['v2.0.0'],
  });
  assert.equal(skipped.release, false);

  const publish = createReleasePlan({
    manifestSource: JSON.stringify({ version: '1.1.0', release: true }),
    changelogSource: '## [1.1.0] - 2026-12-28\n\n### Added\n- Something new.\n',
    publishedTags: ['v1.0.0'],
  });
  assert.equal(publish.release, true);
  assert.equal(publish.version.value, '1.1.0');

  assert.throws(() => createReleasePlan({
    manifestSource: JSON.stringify({ version: '1.1.0', release: true }),
    changelogSource: '# Changelog\n',
    publishedTags: ['v1.0.0'],
  }), /exactly one/);
});
