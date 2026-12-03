import * as fs from 'fs';
import * as path from 'path';
import { loadSkillsRegistry, resolveRegistryAssetPath } from '../utils/registryLoader';

export interface SkillEntry {
  readonly name: string;
  readonly category: string;
  readonly description: string;
  readonly filePath: string;
  readonly relativePath: string;
}

function parseSkillDescription(filePath: string): string {
  try {
    const content = fs.readFileSync(filePath, 'utf-8');
    const fmMatch = content.match(/^---\s*\n([\s\S]*?)\n---/);
    if (fmMatch) {
      const descMatch = fmMatch[1].match(/description:\s*['"]?(.+?)['"]?\s*$/m);
      if (descMatch) {
        return descMatch[1].trim();
      }
    }
    return '';
  } catch {
    return '';
  }
}

function toTitleCase(str: string): string {
  return str
    .split('-')
    .map((word) => word.charAt(0).toUpperCase() + word.slice(1))
    .join(' ');
}

export function collectSkillEntries(
  workspaceRoot: string | undefined,
  extensionPath: string,
): SkillEntry[] {
  const registryEntries = collectSkillEntriesFromRegistry(workspaceRoot, extensionPath);
  if (registryEntries.length > 0) {
    return registryEntries;
  }

  const entries: SkillEntry[] = [];
  const seen = new Set<string>();

  const searchDirs: Array<{ base: string; prefix: string }> = [];
  if (workspaceRoot) {
    searchDirs.push({ base: path.join(workspaceRoot, '.github', 'skills'), prefix: '.github/skills' });
  }
  searchDirs.push({ base: path.join(extensionPath, '.github', 'frontier', 'skills'), prefix: '.github/skills' });

  for (const { base, prefix } of searchDirs) {
    if (!fs.existsSync(base)) { continue; }

    let categories: string[];
    try {
      categories = fs.readdirSync(base).filter((d) => {
        try { return fs.statSync(path.join(base, d)).isDirectory(); } catch { return false; }
      });
    } catch { continue; }

    for (const category of categories) {
      const categoryDir = path.join(base, category);
      let skillDirs: string[];
      try {
        skillDirs = fs.readdirSync(categoryDir).filter((d) => {
          try { return fs.statSync(path.join(categoryDir, d)).isDirectory(); } catch { return false; }
        });
      } catch { continue; }

      for (const skillName of skillDirs) {
        const skillFile = path.join(categoryDir, skillName, 'SKILL.md');
        const key = `${category}/${skillName}`;
        if (seen.has(key) || !fs.existsSync(skillFile)) { continue; }
        seen.add(key);

        entries.push({
          name: toTitleCase(skillName),
          category,
          description: parseSkillDescription(skillFile),
          filePath: skillFile,
          relativePath: `${prefix}/${category}/${skillName}/SKILL.md`,
        });
      }
    }
  }

  return entries.sort((a, b) => a.category.localeCompare(b.category) || a.name.localeCompare(b.name));
}

function collectSkillEntriesFromRegistry(
  workspaceRoot: string | undefined,
  extensionPath: string,
): SkillEntry[] {
  const registry = loadSkillsRegistry(workspaceRoot, extensionPath);
  if (!registry) {
    return [];
  }

  const entries: SkillEntry[] = [];
  const seen = new Set<string>();

  for (const skill of registry.skills) {
    if (!skill?.path || !skill.name || !skill.category) { continue; }
    const key = `${skill.category}/${skill.name}`;
    if (seen.has(key)) { continue; }

    const absolutePath = resolveRegistryAssetPath(workspaceRoot, extensionPath, skill.path);
    if (!absolutePath) { continue; }

    seen.add(key);
    entries.push({
      name: toTitleCase(skill.name),
      category: skill.category,
      description: skill.description ?? '',
      filePath: absolutePath,
      relativePath: skill.path.replace(/\\/g, '/'),
    });
  }

  return entries.sort((a, b) => a.category.localeCompare(b.category) || a.name.localeCompare(b.name));
}
