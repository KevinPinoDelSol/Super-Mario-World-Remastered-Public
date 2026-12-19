# Agent Rules

This file defines the rules every agent must follow when working on this
project. Read it before making any change.

## Version control

- Never make a commit without permission. Every change must go through
  human supervision before it is committed.

## No AI-generated art

- Your task is to modify code, not to create visual assets, write dialogue
  lines, or anything of the sort.
- If an asset is required to complete the task, notify it instead of adding
  it yourself.

## UI built with scenes

- Complex interfaces are designed using scenes. Avoid writing large amounts
  of code to define scenes, and avoid using the `draw` method to render
  things on screen.
- If an interface is dynamic or repeats components, create a subscene for
  that component and instantiate it. Example:

```gdscript
func fill_list() -> void:
  for item_data in items:
    var list_item := button_item_scene.instantiate()
    list_item.setup(item_data)
    list_container.add_child(list_item)
```

## Getters and setters

- Avoid single-line getters and setters unless they contain a calculation.
  This keeps the code free of unnecessary boilerplate.

## Boolean check methods

- Methods that return a boolean check start with `is_`, `can_`, `has_` or
  another clear verb (for example `is_skin_unlocked`, `has_enough_money`).

## Language

- All code and documentation is in English. Even if the user speaks Spanish,
  the project is in English.

## Typing

- Use static typing whenever possible.

## Formatting

- Try to keep lines at 80 characters or fewer.
- Avoid single-line `if`/`else` statements.

## Indentation

- Indent with tabs, never with spaces.
- When a blank line sits between two lines that share the same indentation,
  that blank line must contain the same number of tabs as the lines around
  it.

## Class documentation

- When writing a class, document what it does, how it is used, and where it
  is used.
- Always use `class_name`.
