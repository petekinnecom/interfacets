# Feature Plan: JS Registry Generation from Component Contracts

## Objective
Extend the `components.yml` component contract to support generating a JavaScript registry file. This ensures that the component definitions used for Ruby-side test validation are also the source of truth for the React frontend's component registry.

## Proposed Contract Extension

The `components.yml` will be updated to include an optional `js` section for each component.

### YAML Schema (Option A)

```yaml
TextField:
  js:
    import:
      path: 'components/TextField' # Required: The path for the import statement
      export: 'MyComponent'        # Optional: The name of the exported member
      default: true                # Optional: Whether it's a default export
  props:
    # ... existing validation schema ...
```

### Mapping Logic

| Configuration | JS Import Statement | Registry Mapping |
| :--- | :--- | :--- |
| `path: 'p'` | `import { TextField } from 'p'` | `TextField: TextField` |
| `path: 'p'`, `export: 'C'` | `import { C as TextField } from 'p'` | `TextField: TextField` |
| `path: 'p'`, `default: true` | `import TextField from 'p'` | `TextField: TextField` |

*Note: The YAML key (e.g., `TextField`) is always used as the alias in the JS registry to ensure consistency with how it's called from Ruby.*

---

## Service API

A new service class `Interfacets::Registry` will be introduced to handle the generation.

```ruby
# Example usage in a Rake task or build script
Interfacets::Registry.generate(
  input: 'config/interfacets/components.yml',
  output: 'frontend/src/registry.js'
)
```

### `Interfacets::Registry.generate` Requirements

1.  **Load Contracts**: Read and parse the `components.yml`.
2.  **Filter components**: Identify components that have a `js` section.
3.  **Generate Imports**: Create the appropriate `import` statements based on the mapping logic above.
4.  **Generate Export**: Create an `export const registry = { ... }` object.
5.  **Write File**: Save the generated string to the specified output path.

---

## Implementation Details

### 1. `Interfacets::Registry` Class
- Should reside in `gem/lib/interfacets/registry.rb`.
- Should use `YAML.load_file` (or similar) to parse the source.
- Should handle errors like missing files or invalid YAML gracefully.

### 2. Integration with Existing Registry
- The existing `Interfacets::Test::ComponentRegistry` already handles loading the YAML for validation.
- Consider refactoring `ComponentRegistry` to share the loading logic or have `Interfacets::Registry` utilize it.

---

## Testing Strategy

1.  **Unit Tests**: Create `gem/test/registry_test.rb` to verify the mapping logic for all three import scenarios (Named, Default, and Aliased Named).
2.  **Integration Test**: Verify that a sample `components.yml` generates the expected `registry.js` content.
3.  **Validation**: Ensure that components without a `js` section (e.g., standard HTML elements like `div`) are correctly ignored during generation.

---

## Concerns & Future Considerations

### 1. Bundle Size (Dynamic Imports)
The current plan generates static imports, which could lead to large initial bundles. **We do not care about this**

### 3. Build Automation
The registry needs to be regenerated whenever `components.yml` changes. The rake task should be available to other gems/applications that use interfacets. We should not make a railtie, but instead have a rake file that can be manually required in a top-level Rakefile by an including project.
- **Action**: Propose adding a Rake task (e.g., `rake interfacets:generate_registry`) and documenting its use in a file watcher or CI pipeline.
