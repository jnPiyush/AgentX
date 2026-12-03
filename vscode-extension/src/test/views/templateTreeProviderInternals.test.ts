import { strict as assert } from 'assert';
import * as fs from 'fs';
import * as os from 'os';
import * as path from 'path';
import { FrontierContext } from '../../frontierContext';
import { parseTemplate, resolveTemplateFiles, TemplateDef } from '../../views/templateTreeProviderInternals';
import { clearRegistryCache } from '../../utils/registryLoader';

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

const WORKSPACE_TEMPLATES = path.join('.github', 'templates');
const RUNTIME_TEMPLATES = path.join('.frontier', 'runtime', 'templates');
const PRD_AND_ADR = {
  'PRD-TEMPLATE.md': '---\ninputs:\n a:\n  description: "x"\n  required: true\n---\n# PRD',
  'ADR-TEMPLATE.md': '---\ninputs:\n a:\n  description: "y"\n  required: true\n---\n# ADR',
};

let tmpRoot: string;

function useTempRoot(): void {
  beforeEach(() => {
    tmpRoot = fs.mkdtempSync(path.join(os.tmpdir(), 'frontier-tmpl-'));
  });
  afterEach(() => {
    fs.rmSync(tmpRoot, { recursive: true, force: true });
  });
}

function stubContext(workspaceRoot: string): FrontierContext {
  return { workspaceRoot } as unknown as FrontierContext;
}

function writeTemplates(root: string, relativeDir: string, files: Record<string, string>): string {
  const dir = path.join(root, relativeDir);
  fs.mkdirSync(dir, { recursive: true });
  for (const [name, content] of Object.entries(files)) {
    fs.writeFileSync(path.join(dir, name), content, 'utf-8');
  }
  return dir;
}

// Resolve, then parse each file by its base name, as Mission Control's Library page does.
function listTemplates(root: string): TemplateDef[] {
  return resolveTemplateFiles(stubContext(root)).map((filePath) => parseTemplate(filePath, path.basename(filePath)));
}

// ---------------------------------------------------------------------------
// resolveTemplateFiles
// ---------------------------------------------------------------------------

describe('resolveTemplateFiles', () => {
  useTempRoot();

  it('returns no files when templates dir does not exist', () => {
    assert.deepEqual(resolveTemplateFiles(stubContext(tmpRoot)), []);
  });

  it('lists templates from hidden runtime defaults when no workspace override exists', () => {
    writeTemplates(tmpRoot, RUNTIME_TEMPLATES, {
      'PRD-TEMPLATE.md': '---\ninputs:\n a:\n  description: "runtime"\n  required: true\n---\n# PRD',
    });

    const templates = listTemplates(tmpRoot);
    assert.equal(templates.length, 1);
    assert.equal(templates[0].name, 'PRD');
    assert.ok(templates[0].filePath.includes(RUNTIME_TEMPLATES));
  });

  it('prefers workspace template overrides over hidden runtime defaults', () => {
    writeTemplates(tmpRoot, WORKSPACE_TEMPLATES, {
      'PRD-TEMPLATE.md': '---\ninputs:\n a:\n  description: "workspace"\n  required: true\n---\n# PRD',
    });
    writeTemplates(tmpRoot, RUNTIME_TEMPLATES, {
      'PRD-TEMPLATE.md': '---\ninputs:\n a:\n  description: "runtime"\n  required: false\n---\n# PRD',
    });

    const files = resolveTemplateFiles(stubContext(tmpRoot));
    assert.equal(files.length, 1);
    assert.ok(files[0].includes(WORKSPACE_TEMPLATES));
  });

  it('returns no files when templates dir is empty', () => {
    writeTemplates(tmpRoot, WORKSPACE_TEMPLATES, {});
    assert.deepEqual(resolveTemplateFiles(stubContext(tmpRoot)), []);
  });

  it('lists template files', () => {
    writeTemplates(tmpRoot, WORKSPACE_TEMPLATES, {
      'PRD-TEMPLATE.md': '---\ninputs:\n a:\n  description: "test"\n  required: true\n---\n# PRD',
      'ADR-TEMPLATE.md': '---\ninputs:\n b:\n  description: "other"\n  required: false\n---\n# ADR',
    });

    const names = listTemplates(tmpRoot).map((t) => t.name);
    assert.equal(names.length, 2);
    assert.ok(names.includes('ADR'));
    assert.ok(names.includes('PRD'));
  });

  it('returns the template file path to open', () => {
    writeTemplates(tmpRoot, WORKSPACE_TEMPLATES, {
      'PRD-TEMPLATE.md': '---\ninputs:\n a:\n  description: "test"\n  required: true\n---\n# PRD',
    });

    const files = resolveTemplateFiles(stubContext(tmpRoot));
    assert.equal(files.length, 1);
    assert.ok(files[0].includes('PRD-TEMPLATE.md'));
  });

  it('counts the inputs of each resolved template', () => {
    writeTemplates(tmpRoot, WORKSPACE_TEMPLATES, {
      'PRD-TEMPLATE.md': '---\ninputs:\n a:\n  description: "x"\n  required: true\n b:\n  description: "y"\n  required: false\n---\n# PRD',
    });

    assert.equal(listTemplates(tmpRoot)[0].inputs.length, 2);
  });

  it('handles template with no frontmatter', () => {
    writeTemplates(tmpRoot, WORKSPACE_TEMPLATES, {
      'SIMPLE-TEMPLATE.md': '# Just a heading\nNo frontmatter here.',
    });

    const templates = listTemplates(tmpRoot);
    assert.equal(templates.length, 1);
    assert.equal(templates[0].name, 'SIMPLE');
    assert.equal(templates[0].inputs.length, 0);
  });

  it('ignores non-md files', () => {
    writeTemplates(tmpRoot, WORKSPACE_TEMPLATES, {
      'PRD-TEMPLATE.md': '---\ninputs:\n a:\n  description: "x"\n  required: true\n---\n# PRD',
      'README.txt': 'Not a template',
    });

    const templates = listTemplates(tmpRoot);
    assert.equal(templates.length, 1);
    assert.equal(templates[0].name, 'PRD');
  });

  describe('JSON registry path', () => {
    beforeEach(() => clearRegistryCache());
    afterEach(() => clearRegistryCache());

    it('prefers templates.json registry over filesystem scan when registry is present', () => {
      writeTemplates(tmpRoot, WORKSPACE_TEMPLATES, PRD_AND_ADR);
      writeTemplates(tmpRoot, path.join('.github', 'registries'), {
        'templates.json': JSON.stringify({
          $schemaVersion: 1,
          totalCount: 1,
          templates: [{ name: 'PRD', path: '.github/templates/PRD-TEMPLATE.md' }],
        }, null, 2),
      });

      const names = listTemplates(tmpRoot).map((t) => t.name);
      assert.ok(names.includes('PRD'), 'registry-listed template should appear');
      assert.ok(!names.includes('ADR'), 'template absent from registry should be excluded when registry is present');
    });

    it('falls back to filesystem scan when templates.json is absent', () => {
      writeTemplates(tmpRoot, WORKSPACE_TEMPLATES, PRD_AND_ADR);

      const names = listTemplates(tmpRoot).map((t) => t.name);
      assert.ok(names.includes('PRD'), 'PRD should appear via filesystem scan');
      assert.ok(names.includes('ADR'), 'ADR should appear via filesystem scan when no registry exists');
    });
  });
});

// ---------------------------------------------------------------------------
// parseTemplate
// ---------------------------------------------------------------------------

describe('parseTemplate', () => {
  useTempRoot();

  function parseOne(fileName: string, content: string): TemplateDef {
    const dir = writeTemplates(tmpRoot, WORKSPACE_TEMPLATES, { [fileName]: content });
    return parseTemplate(path.join(dir, fileName), fileName);
  }

  it('parses inputs with all properties', () => {
    const def = parseOne(
      'TEST-TEMPLATE.md',
      '---\ninputs:\n epic_title:\n  description: "Title of the Epic"\n  required: true\n  default: ""\n priority:\n  description: "Priority level"\n  required: false\n  default: "p2"\n---\n# Test',
    );

    assert.equal(def.name, 'TEST');
    assert.equal(def.inputs.length, 2);

    assert.equal(def.inputs[0].name, 'epic_title');
    assert.equal(def.inputs[0].description, 'Title of the Epic');
    assert.equal(def.inputs[0].required, true);
    assert.equal(def.inputs[0].defaultValue, '');

    assert.equal(def.inputs[1].name, 'priority');
    assert.equal(def.inputs[1].description, 'Priority level');
    assert.equal(def.inputs[1].required, false);
    assert.equal(def.inputs[1].defaultValue, 'p2');
  });

  it('returns empty inputs for file without frontmatter', () => {
    const def = parseOne('PLAIN-TEMPLATE.md', '# No frontmatter');

    assert.equal(def.name, 'PLAIN');
    assert.equal(def.inputs.length, 0);
  });
});
