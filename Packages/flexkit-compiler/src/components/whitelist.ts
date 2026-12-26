/**
 * Component Whitelist
 *
 * Defines the set of components that Agents are allowed to use.
 * Using only whitelisted components reduces generation errors.
 */

export const COMPONENT_WHITELIST: Record<string, string[]> = {
  // Layout
  layout: ['View', 'ScrollView', 'ListView', 'FlatList', 'StackView'],

  // Text
  text: ['Text', 'TextInput'],

  // Media
  media: ['Image', 'Video'],

  // Interactive
  interactive: ['Button', 'Switch', 'Slider', 'CheckBox'],

  // Feedback
  feedback: ['Toast', 'Alert', 'Modal'],

  // Navigation
  navigation: ['Navigator', 'TabBar'],
};

/** All allowed component names as a flat set */
const ALL_COMPONENTS = new Set<string>(
  Object.values(COMPONENT_WHITELIST).flat()
);

/**
 * Validate whether a JSX tag name is in the whitelist.
 */
export function validateComponent(tagName: string): boolean {
  return ALL_COMPONENTS.has(tagName);
}

/**
 * Get the category of a component.
 */
export function getComponentCategory(tagName: string): string | undefined {
  for (const [category, components] of Object.entries(COMPONENT_WHITELIST)) {
    if (components.includes(tagName)) {
      return category;
    }
  }
  return undefined;
}

/**
 * Get all whitelisted component names.
 */
export function getAllComponents(): string[] {
  return Array.from(ALL_COMPONENTS);
}
