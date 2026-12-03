import * as fs from 'fs';
import * as path from 'path';
import { FrontierContext } from '../frontierContext';
import { collectAssetFiles } from '../utils/runtimeAssets';
import { loadTemplatesRegistry, resolveRegistryAssetPath } from '../utils/registryLoader';

interface TemplateInput {
 name: string;
 description: string;
 required: boolean;
 defaultValue: string;
}

export interface TemplateDef {
 name: string;
 filePath: string;
 inputs: TemplateInput[];
}

export function resolveTemplateFiles(agentx: FrontierContext): string[] {
 const workspaceRoot = agentx.workspaceRoot;
 const extensionPath = agentx.extensionContext?.extensionPath;

 const registry = loadTemplatesRegistry(workspaceRoot, extensionPath);
 if (registry && registry.templates.length > 0) {
  const resolved: string[] = [];
  const seen = new Set<string>();
  for (const tmpl of registry.templates) {
   if (!tmpl?.path) { continue; }
   const absolute = resolveRegistryAssetPath(workspaceRoot, extensionPath, tmpl.path);
   if (!absolute || seen.has(absolute)) { continue; }
   seen.add(absolute);
   resolved.push(absolute);
  }
  if (resolved.length > 0) {
   return resolved.sort((a, b) => path.basename(a).localeCompare(path.basename(b)));
  }
 }

 return collectAssetFiles(
  workspaceRoot,
  extensionPath,
  '.github/templates',
  (entry) => entry.endsWith('.md'),
 );
}

export function parseTemplate(filePath: string, fileName: string): TemplateDef {
 const name = fileName.replace(/-TEMPLATE\.md$/i, '').replace(/\.md$/i, '');
 const inputs: TemplateInput[] = [];

 try {
  const content = fs.readFileSync(filePath, 'utf-8');
  const fmMatch = content.match(/^---\r?\n([\s\S]*?)\r?\n---/);
  if (fmMatch) {
   const fm = fmMatch[1];
   const inputsMatch = fm.match(/^inputs:\s*\r?\n([\s\S]*)/m);
   if (inputsMatch) {
    const block = inputsMatch[1];
    const lines = block.split(/\r?\n/);
    let currentInput: Partial<TemplateInput> | null = null;

    for (const line of lines) {
     const keyMatch = line.match(/^ (\w[\w-]*):\s*$/);
     if (keyMatch) {
      if (currentInput && currentInput.name) {
       inputs.push({
        name: currentInput.name,
        description: currentInput.description || '',
        required: currentInput.required || false,
        defaultValue: currentInput.defaultValue || '',
       });
      }
      currentInput = { name: keyMatch[1] };
      continue;
     }

     if (currentInput) {
      const propMatch = line.match(/^\s{2,}(\w+):\s*(.*)$/);
      if (propMatch) {
       const [, prop, val] = propMatch;
       const cleanVal = val.replace(/^["']|["']$/g, '').trim();
       switch (prop) {
        case 'description':
         currentInput.description = cleanVal;
         break;
        case 'required':
         currentInput.required = cleanVal === 'true';
         break;
        case 'default':
         currentInput.defaultValue = cleanVal;
         break;
       }
      }
     }
    }

    if (currentInput && currentInput.name) {
     inputs.push({
      name: currentInput.name,
      description: currentInput.description || '',
      required: currentInput.required || false,
      defaultValue: currentInput.defaultValue || '',
     });
    }
   }
  }
 } catch {
  // Ignore unreadable template files and surface zero inputs.
 }

 return { name, filePath, inputs };
}