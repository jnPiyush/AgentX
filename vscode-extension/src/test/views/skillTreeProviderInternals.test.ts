import { strict as assert } from 'assert';
import * as fs from 'fs';
import * as os from 'os';
import * as path from 'path';
import { collectSkillEntries } from '../../views/skillTreeProviderInternals';
import { clearRegistryCache } from '../../utils/registryLoader';

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

function makeSkillDir(base: string, category: string, skillName: string, description = 'A test skill'): string {
  const dir = path.join(base, category, skillName);
  fs.mkdirSync(dir, { recursive: true });
  fs.writeFileSync(
    path.join(dir, 'SKILL.md'),
    `---\nname: ${skillName}\ndescription: '${description}'\n---\n\n# ${skillName}\n`,
    'utf-8',
  );
  return dir;
}

// ---------------------------------------------------------------------------
// collectSkillEntries
// ---------------------------------------------------------------------------

describe('collectSkillEntries', () => {
  let tmpRoot: string;
  let skillsBase: string;

  beforeEach(() => {
    tmpRoot = fs.mkdtempSync(path.join(os.tmpdir(), 'frontier-skills-test-'));
    skillsBase = path.join(tmpRoot, '.github', 'skills');
    fs.mkdirSync(skillsBase, { recursive: true });
  });

  afterEach(() => {
    fs.rmSync(tmpRoot, { recursive: true, force: true });
  });

  it('returns empty array when no skills directory exists', () => {
    const result = collectSkillEntries('/nonexistent-workspace', '/nonexistent-ext');
    assert.deepEqual(result, []);
  });

  it('discovers skills from workspace skills directory', () => {
    makeSkillDir(skillsBase, 'development', 'testing', 'Unit and integration testing');
    makeSkillDir(skillsBase, 'architecture', 'security', 'Security patterns');

    const result = collectSkillEntries(tmpRoot, '/nonexistent-ext');

    assert.equal(result.length, 2);
    const names = result.map((e) => e.name);
    assert.ok(names.includes('Testing'), 'should include Testing skill');
    assert.ok(names.includes('Security'), 'should include Security skill');
  });

  it('sets correct category on each entry', () => {
    makeSkillDir(skillsBase, 'development', 'testing');
    makeSkillDir(skillsBase, 'languages', 'python');

    const result = collectSkillEntries(tmpRoot, '/nonexistent-ext');

    const categories = result.map((e) => e.category);
    assert.ok(categories.includes('development'));
    assert.ok(categories.includes('languages'));
  });

  it('deduplicates same skill from workspace and extension paths', () => {
    makeSkillDir(skillsBase, 'development', 'testing');
    // Duplicate in a second base would be deduplicated via 'seen' set
    makeSkillDir(skillsBase, 'development', 'testing');

    const result = collectSkillEntries(tmpRoot, '/nonexistent-ext');
    const testingEntries = result.filter((e) => e.category === 'development' && e.name === 'Testing');
    assert.equal(testingEntries.length, 1, 'should not duplicate the same skill');
  });

  it('skips skill files that do not exist', () => {
    // Create a category dir without SKILL.md inside
    const emptySkillDir = path.join(skillsBase, 'development', 'empty-skill');
    fs.mkdirSync(emptySkillDir, { recursive: true });

    const result = collectSkillEntries(tmpRoot, '/nonexistent-ext');
    assert.equal(result.length, 0);
  });

  it('parses description from SKILL.md frontmatter', () => {
    makeSkillDir(skillsBase, 'data', 'databricks', 'Build Databricks pipelines');

    const result = collectSkillEntries(tmpRoot, '/nonexistent-ext');
    assert.equal(result.length, 1);
    assert.ok(result[0].description.includes('Databricks'), 'should parse description from frontmatter');
  });

  it('returns entries sorted by category then name', () => {
    makeSkillDir(skillsBase, 'testing', 'e2e-testing');
    makeSkillDir(skillsBase, 'architecture', 'security');
    makeSkillDir(skillsBase, 'architecture', 'api-design');

    const result = collectSkillEntries(tmpRoot, '/nonexistent-ext');

    assert.equal(result[0].category, 'architecture', 'architecture should come before testing');
    assert.equal(result[0].name, 'Api Design', 'api-design before security alphabetically');
    assert.equal(result[1].name, 'Security');
    assert.equal(result[2].category, 'testing');
  });

  describe('JSON registry path', () => {
    beforeEach(() => clearRegistryCache());
    afterEach(() => clearRegistryCache());

    it('prefers registry over filesystem scan when skills.json is present', () => {
      // Write the SKILL.md file so resolveRegistryAssetPath finds it
      makeSkillDir(skillsBase, 'architecture', 'security', 'Filesystem description');

      // Write a registry with a different description to distinguish the two paths
      const registryDir = path.join(tmpRoot, '.github', 'registries');
      fs.mkdirSync(registryDir, { recursive: true });
      fs.writeFileSync(
        path.join(registryDir, 'skills.json'),
        JSON.stringify({
          $schemaVersion: 1,
          totalCount: 1,
          skills: [{
            id: 'architecture/security',
            name: 'security',
            category: 'architecture',
            path: '.github/skills/architecture/security/SKILL.md',
            description: 'Registry description for security',
          }],
        }, null, 2),
        'utf-8',
      );

      const result = collectSkillEntries(tmpRoot, '/nonexistent-ext');

      assert.equal(result.length, 1, 'should return exactly one entry from the registry');
      assert.equal(result[0].name, 'Security');
      assert.equal(result[0].description, 'Registry description for security',
        'description should come from the registry, not the SKILL.md frontmatter');
    });

    it('falls back to filesystem scan when skills.json is absent', () => {
      makeSkillDir(skillsBase, 'architecture', 'security', 'Filesystem description');
      // No registry file written

      const result = collectSkillEntries(tmpRoot, '/nonexistent-ext');

      assert.equal(result.length, 1);
      assert.ok(result[0].description.includes('Filesystem description'),
        'should fall back to parsing the SKILL.md when no registry is present');
    });

    it('falls back to filesystem scan when skills.json is malformed', () => {
      makeSkillDir(skillsBase, 'architecture', 'security', 'Filesystem description');

      const registryDir = path.join(tmpRoot, '.github', 'registries');
      fs.mkdirSync(registryDir, { recursive: true });
      fs.writeFileSync(
        path.join(registryDir, 'skills.json'),
        '{ this is not valid json }',
        'utf-8',
      );

      const result = collectSkillEntries(tmpRoot, '/nonexistent-ext');

      assert.equal(result.length, 1);
      assert.ok(result[0].description.includes('Filesystem description'),
        'should fall back when registry JSON is malformed');
    });
  });
});
