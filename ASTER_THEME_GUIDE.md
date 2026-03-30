# 🎨 Health Connect - Aster Health Theme Guide

## Color Palette (Inspired by Aster Health)

### Primary Colors
- **Aster Green** (Primary): `#0D9C29` 
  - Represents: Healing, Healthcare, Growth
  - Usage: Primary buttons, active states, success indicators
  
- **Professional Blue** (Secondary): `#0D719C`
  - Represents: Trust, Professionalism, Care
  - Usage: Secondary actions, links, information elements

### Supporting Colors
- **Healing Teal**: `#0D9C78`
  - Alternative accent color
  - Usage: Highlights, secondary elements

- **Clean White**: `#FFFFFF`
  - Cards, surfaces, backgrounds
  
- **Light Gray-Blue**: `#F5F7FA`
  - Main app background
  - Provides clean, clinical feel

### Functional Colors
- **Error Red**: `#E53935`
  - Error states, destructive actions
  
- **Success Green**: `#0D9C29`
  - Success states, confirmations
  
- **Warning Orange**: `#FF9800`
  - Warnings, pending states

## Typography

### Font Family
- Default: System font (San Francisco on iOS, Roboto on Android)

### Font Sizes & Weights
```dart
// Headings
Display Large:    32px - Bold
Display Medium:   28px - Bold  
Display Small:    24px - Bold
Headline:         20px - Semi-Bold
Title Large:      18px - Semi-Bold
Title Medium:     16px - Semi-Bold

// Body Text
Body Large:       16px - Regular (Color: #475569)
Body Medium:      14px - Regular (Color: #64748B)
Label Large:      14px - Semi-Bold
```

## Component Styling

### Cards
- **Border Radius**: 12px
- **Elevation**: 2
- **Shadow Color**: Green with 10% opacity
- **Background**: White

### Buttons
#### Primary Buttons (Green)
- **Background**: `#0D9C29`
- **Text**: White
- **Border Radius**: 10px
- **Padding**: 24px horizontal, 14px vertical
- **Elevation**: 2
- **Font Size**: 16px, Semi-Bold

#### Secondary Buttons
- **Background**: Transparent or White
- **Text**: `#0D719C` (Blue)
- **Border**: 1px solid `#0D719C`

### Input Fields
- **Background**: Light gray (`#F9FAFB`)
- **Border Radius**: 10px
- **Border**: 1px solid `#E5E7EB`
- **Focused Border**: 2px solid `#0D9C29` (Green)
- **Error Border**: 1px solid `#E53935` (Red)
- **Content Padding**: 16px horizontal, 16px vertical

### App Bars
- **Background**: `#0D9C29` (Green)
- **Text**: White
- **Elevation**: 0 (Flat, modern look)
- **Title Alignment**: Center
- **Font Size**: 20px, Semi-Bold

### Icons
- **Default Color**: `#0D9C29` (Green)
- **Size**: 24px
- **Active States**: Green or Blue depending on context

## Design Principles

### 1. Clean & Clinical
- Ample white space
- Clear visual hierarchy
- Minimal decorative elements

### 2. Accessible
- High contrast text
- Clear, readable fonts
- Touch-friendly button sizes (minimum 48x48px)

### 3. Trustworthy
- Professional color scheme
- Consistent spacing and alignment
- Clear visual feedback

### 4. Healthcare-Focused
- Green as primary color (healing, health)
- Blue as secondary (trust, professionalism)
- Clean, hygienic aesthetic

## Usage Examples

### Primary Action Button
```dart
ElevatedButton(
  onPressed: () {},
  child: Text('Book Appointment'),
  style: ElevatedButton.styleFrom(
    backgroundColor: Color(0xFF0D9C29),
    padding: EdgeInsets.symmetric(horizontal: 24, vertical: 14),
  ),
)
```

### Card Component
```dart
Card(
  elevation: 2,
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(12),
  ),
  child: Padding(
    padding: EdgeInsets.all(16),
    child: Text('Content'),
  ),
)
```

### Input Field
```dart
TextField(
  decoration: InputDecoration(
    hintText: 'Enter your name',
    filled: true,
    fillColor: Colors.grey.shade50,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
    ),
  ),
)
```

### Status Badge
```dart
Container(
  padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
  decoration: BoxDecoration(
    color: Color(0xFF0D9C29).withOpacity(0.1),
    borderRadius: BorderRadius.circular(20),
    border: Border.all(
      color: Color(0xFF0D9C29).withOpacity(0.3),
    ),
  ),
  child: Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(Icons.check_circle, size: 16, color: Color(0xFF0D9C29)),
      SizedBox(width: 6),
      Text(
        'Completed',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: Color(0xFF0D9C29),
        ),
      ),
    ],
  ),
)
```

## Spacing Guidelines

Use consistent spacing values:
- **4px**: Micro spacing (icon padding, small gaps)
- **8px**: Small spacing (between related elements)
- **12px**: Medium spacing (card padding)
- **16px**: Large spacing (section padding)
- **24px**: Extra large spacing (major sections)
- **32px+**: Page-level spacing

## Iconography

### Recommended Icon Sets
- Material Icons (built-in)
- FontAwesome (if needed)

### Icon Usage
- **Navigation**: 24px
- **Action Buttons**: 20-24px
- **Status Indicators**: 16-20px
- **Decorative**: 24-32px

## Best Practices

1. **Consistency**: Use theme colors consistently across all screens
2. **Accessibility**: Maintain WCAG AA contrast ratios
3. **Clarity**: Ensure clear visual hierarchy
4. **Feedback**: Provide visual feedback for all interactions
5. **Simplicity**: Keep designs clean and uncluttered

## Color Psychology in Healthcare

### Green (#0D9C29)
- Associated with healing, growth, renewal
- Calming and reassuring
- Represents health and vitality
- Most appropriate for healthcare apps

### Blue (#0D719C)
- Conveys trust and professionalism
- Associated with medical expertise
- Calming and stable
- Good for informational elements

### White Space
- Creates clean, clinical feel
- Improves readability
- Reduces cognitive load
- Essential for healthcare UX

---

**Note**: This theme is inspired by Aster Health's design language and adapted for Health Connect while maintaining our unique brand identity.
