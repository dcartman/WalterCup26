# WalterCup26 Component Documentation

## Overview
This document provides comprehensive documentation for all reusable components in the WalterCup26 app.

## Components

### 1. PromptEditorView
**Location**: `Components/PromptEditorView.swift`

**Purpose**: A reusable component for editing prompt text with character count and reset functionality.

**Props**:
- `text`: Binding to the text being edited
- `defaultText`: Default text to show when reset
- `title`: Section title for the prompt
- `onReset`: Action to perform when reset button is tapped

**Usage Example**:
```swift
PromptEditorView(
    text: $promptText,
    defaultText: "Default analysis prompt",
    title: "Pre-Game Analysis",
    onReset: { resetToDefault() }
)
```

**Features**:
- TextEditor with binding support
- Character count display
- Reset button functionality
- Customizable title

**Best For**: Any view requiring text editing with character count display

---

### 2. ToggleSectionView
**Location**: `Components/ToggleSectionView.swift`

**Purpose**: A reusable section component with toggles and optional footer.

**Props**:
- `title`: Section title
- `footer`: Optional footer text
- `toggles`: Array of toggle configurations (label, key, binding)

**Usage Example**:
```swift
ToggleSectionView(
    title: "Data Set Toggles",
    footer: "Enable data sources to include in AI analysis",
    toggles: [
        ("Match Statistics", "stats", $statsEnabled),
        ("Historical Context", "history", $historyEnabled)
    ]
)
```

**Features**:
- Standardized section header
- Multiple toggle switches with bindings
- Optional footer text
- Clean, organized layout

**Best For**: Settings sections with toggle switches

---

### 3. DataSetFormView
**Location**: `Components/DataSetFormView.swift`

**Purpose**: Form component for adding custom data sets with name, prompt, and URL fields.

**Props**:
- `name`: Binding to data set name
- `prompt`: Binding to data set prompt text
- `url`: Binding to data set URL
- `onAdd`: Action to perform when Add button is tapped
- `addButtonDisabled`: Controls when Add button is disabled

**Usage Example**:
```swift
DataSetFormView(
    name: $dataSetName,
    prompt: $dataSetPrompt,
    url: $dataSetURL,
    onAdd: addDataSet,
    addButtonDisabled: name.isEmpty
)
```

**Features**:
- Three form fields with bindings
- Add button with validation
- Consistent styling

**Best For**: Custom data set creation forms

---

### 4. CollapsibleSectionView
**Location**: `Components/CollapsibleSectionView.swift`

**Purpose**: Standardized section header with optional footer.

**Props**:
- `title`: Section title text
- `footer`: Optional footer text

**Usage Example**:
```swift
CollapsibleSectionView(
    title: "AI Prompt Customization",
    footer: "Customize prompts for different analysis phases"
)
```

**Features**:
- Consistent header styling
- Optional footer support
- Clean section organization

**Best For**: Any section needing header/footer

---

### 5. ButtonStyles Extension
**Location**: `Extensions/ButtonStyles.swift`

**Purpose**: Standard button styles for consistent UI.

**Styles Available**:
- `.primaryButtonStyle()`: Prominent action buttons
- `.secondaryButtonStyle()`: Bordered action buttons
- `.destructiveButtonStyle()`: Destructive actions (red)

**Usage Example**:
```swift
Button("Primary Action") { }
    .primaryButtonStyle()

Button("Secondary") { }
    .secondaryButtonStyle()

Button("Delete") { }
    .destructiveButtonStyle()
```

**Features**:
- Consistent button appearance
- Control size standardization
- Style variations for different actions

**Best For**: All button actions throughout the app

---

## Documentation Complete

The components are well-documented with inline comments and examples. Each component follows SwiftUI best practices and provides:
- Clear purpose and usage
- Consistent patterns
- Reusability across views
- Type safety

The documentation helps team members understand and use the components effectively.
