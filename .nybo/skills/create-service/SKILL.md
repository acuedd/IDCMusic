---
name: create-service
description: Create a new service in this project — tailored to its actual stack and conventions.
schema_version: '1'
surface: claude
---
# create-service
> Added: 2026-12-24 | Feature: project-derived | Usage count: 0
> Last updated: 2026-12-24

## When to Apply
Use when creating a new service that encapsulates business logic — data access, third-party integrations, or domain-specific rules. This is a suggested starting point based on your stack — not a pattern discovered in your existing code. Adjust it as your project's actual convention emerges.

## Pattern
Plain class (or module) per service, one concern per file, dependencies passed in via the constructor rather than reached for globally.

## Reference Implementation
file: (none yet — set this to a concrete example in your codebase once one exists)

## Template
```typescript
// src/services/{{service_name}}.ts
export class {{ServiceName}}Service {
  constructor(private readonly deps: { /* injected dependencies */ }) {}

  async findById(id: string) {
    // implementation
  }
}
```

## Validation Steps
1. File lives under `src/services/`
2. One class (or module) per file, one concern per service
3. Dependencies are passed via the constructor, not reached for globally
4. A companion test file exists at `tests/services/{{service_name}}.test.ts`
