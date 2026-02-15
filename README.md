# Custom Dashboard Builder

> A production-grade Flutter + Dart backend dashboard builder featuring a custom grid-based drag engine, capped undo/redo history, and JSONB-powered layout persistence.

<p align="center">
  <img src="./demo.gif" alt="Dashboard Demo - Mobile View" width="320"/>
  <br>
  <em>Mobile view demo</em>
</p>

**🎯 Built to demonstrate:** Advanced Flutter UI architecture, RESTful API design, complex state management, and production deployment readiness.

---

## TL;DR (60-Second Overview)

**What:** Full-stack drag-and-drop dashboard builder with persistent widget layouts

**Stack:** Flutter 3.x + Dart Frog + PostgreSQL + Docker

**Key Features:**
- Custom drag-and-drop engine (no libraries) with snap-to-grid
- 20-step undo/redo with deep-copy state management
- Auto-save with 3-second debouncing
- Four widget types: Notes, Timers, Charts, Checklists
- RESTful API with proper HTTP semantics and resource cleanup

**Run It:**
```bash
git clone https://github.com/itzjackj/flutter-dashboard-builder.git
cd flutter-dashboard-builder
docker compose up -d            # Start PostgreSQL

# Terminal 1: Start backend
cd server
dart_frog dev

# Terminal 2: Start app
cd ..
flutter run --release
```

**[Skip to Installation →](#installation)**

---

## Project Purpose

This project showcases production-grade mobile development across the full stack. It tackles real-world challenges in building interactive dashboard applications:

- **Custom Drag-and-Drop** — Grid-based positioning system built from scratch
- **State Management** — Undo/redo with deep-copy serialization and memory optimization
- **Backend Design** — RESTful Dart Frog server with PostgreSQL + JSONB flexibility
- **Performance** — Debounced saves, throttled updates, optimistic UI with rollback
- **Architecture** — JWT-ready auth, environment-based config, Docker deployment

---

## Engineering Challenges Solved

Building this required solving non-trivial architectural problems:

### 1. Drag Jitter Prevention
**Problem:** Continuous position updates during drag caused visual stutter  
**Solution:** Implemented fractional grid coordinates with snap-only-on-release, debounced updates to 50ms intervals

### 2. Undo Stack Memory Management
**Problem:** Deep-cloning widget state on every change could cause memory bloat  
**Solution:** JSON-based serialization capped at 20 steps, history only pushed on config changes (not position), automatic cleanup of oldest entries

### 3. Optimistic UI with Rollback
**Problem:** Saving to backend on every change creates lag  
**Solution:** 3-second auto-save debouncing with visual status indicators, rollback strategy for failed saves, unsaved changes dialog on navigation

### 4. Schema Flexibility Without Migrations
**Problem:** Widget types have different configs, frequent schema changes would break deployments  
**Solution:** JSONB column for widget storage, backend validates structure without schema enforcement, type-safe frontend with Dart models

### 5. Cross-Platform Network Configuration
**Problem:** Android emulator uses different localhost addressing than iOS/Web  
**Solution:** Environment-based API URL configuration with fallback to `10.0.2.2:8080` for Android, documented in setup guide

---

## Tech Stack

| Layer | Technology | Why |
|-------|-----------|-----|
| Frontend | Flutter 3.x | Cross-platform with native performance |
| State Management | Riverpod 2.x | Type-safe, testable, compile-time safety |
| Backend | Dart Frog | Fast, type-safe, hot-reload enabled |
| Database | PostgreSQL 15 | JSONB support for flexible schemas |
| UI | Material Design 3 | Consistent, accessible components |
| Auth Storage | flutter_secure_storage | Encrypted JWT token persistence |
| Infrastructure | Docker Compose | Reproducible local environment |

---

## Key Technical Features

### Custom Drag-and-Drop Canvas

Built from scratch without external libraries:

- Grid-based positioning with configurable cell dimensions (100x80px)
- Real-time visual grid overlay when widget is selected
- Fractional coordinates during drag, snap-to-grid on release
- Corner-based resize handles with minimum size constraints

```dart
void _onPanUpdate(DragUpdateDetails d) {
  final dx = d.globalPosition.dx - _dragStart!.dx;
  final dy = d.globalPosition.dy - _dragStart!.dy;
  final deltaCols = dx / widget.cellWidth;
  final deltaRows = dy / widget.rowHeight;

  var newX = (_startX + deltaCols).clamp(0.0, double.infinity);
  var newY = (_startY + deltaRows).clamp(0.0, double.infinity);

  _updateWidgetData(x: newX, y: newY);
}
```

### Undo/Redo System

Full history stack with deep-copy state preservation:

- 20-step history with automatic cleanup
- JSON-based serialization for complex nested configs
- Smart tracking: Only pushes on meaningful changes (not drag updates)
- Separate undo/redo stacks with proper state restoration

```dart
List<Map<String, dynamic>> _deepCopy(List<Map<String, dynamic>> source) {
  return jsonDecode(jsonEncode(source)).cast<Map<String, dynamic>>();
}

void _undo() {
  if (_undoStack.isEmpty) return;
  
  _redoStack.add(_deepCopy(widgets));
  final prev = _undoStack.removeLast();
  
  setState(() {
    widgets = _deepCopy(prev);
    _selectedWidgetId = null;
  });
}
```

### RESTful Backend with Dart Frog

Production-ready API following HTTP standards:

- Environment variable configuration with fallback defaults
- Proper status codes: `200 OK`, `201 Created`, `204 No Content`, `404 Not Found`, `500 Internal Server Error`
- Try-finally blocks ensuring database connections always close
- Server-side input validation with trimming and null checks
- ISO8601 timestamp formatting for cross-platform compatibility

```dart
Future<Response> _createDashboard(RequestContext context) async {
  PostgreSQLConnection? connection;

  try {
    connection = await openDb();

    final body = await context.request.json() as Map<String, dynamic>;
    final name = body['name'] as String?;

    if (name == null || name.trim().isEmpty) {
      return Response.json(
        statusCode: HttpStatus.badRequest,
        body: {'error': 'Dashboard name is required'},
      );
    }

    final result = await connection.query(
      'INSERT INTO dashboards (name) VALUES (@name) RETURNING id, name, created_at',
      substitutionValues: {'name': name.trim()},
    );

    final row = result.first;
    return Response.json(
      statusCode: HttpStatus.created,
      body: {
        'id': row[0].toString(),
        'name': row[1] as String,
        'created_at': (row[2] as DateTime).toIso8601String(),
      },
    );
  } finally {
    await connection?.close();
  }
}
```

### Auto-Save with Debouncing

Intelligent save system balancing data safety with performance:

- 3-second delay after last edit before triggering save
- Visual status indicators: "Saved", "Saving...", "Unsaved"
- Unsaved changes dialog on navigation with Save/Discard/Cancel
- Manual save button in AppBar for immediate persistence

```dart
void _scheduleAutoSave() {
  _autoSaveTimer?.cancel();
  _autoSaveTimer = Timer(const Duration(seconds: 3), () {
    if (_hasUnsavedChanges && mounted) {
      _saveAllWidgets();
    }
  });
}
```

### Multi-Widget Type System

Extensible architecture supporting four widget types:

| Widget Type | Features | Implementation |
|-------------|----------|----------------|
| **Note** | Rich text, font size control, color picker | Config-based state |
| **Timer** | Start/Pause/Reset, MM:SS display, persistence | Stateful with callbacks |
| **Chart** | Reorderable bars, live preview, custom painter | Dynamic data editing |
| **Checklist** | Checkbox items, add/remove, drag-to-reorder | List-based state |

Each widget type includes:
- Custom edit dialog with validation
- Color picker with 12 preset colors
- Responsive layout adapting to container size
- JSON serialization for backend storage

---

## Project Architecture

```
flutter-dashboard-builder/
├── lib/                                  # Flutter frontend
│   ├── api/
│   │   └── api_service.dart              # HTTP client with timeout/retry
│   ├── models/
│   │   └── note.dart                     # Immutable data models
│   ├── providers/
│   │   └── auth_provider.dart            # Riverpod auth state
│   ├── services/
│   │   └── notes_api.dart                # Domain-specific API calls
│   ├── theme/
│   │   └── app_theme.dart                # Material 3 light/dark themes
│   ├── pages/
│   │   ├── login_page.dart               # Auth UI
│   │   ├── register_page.dart
│   │   ├── dashboards_page.dart          # Dashboard list with search/sort
│   │   ├── dashboard_editor_page.dart    # Canvas with undo/redo
│   │   └── widget_picker_page.dart
│   ├── screens/
│   │   └── notes_screen.dart             # Per-dashboard notes CRUD
│   └── widgets/
│       ├── dashboard_canvas.dart         # Grid rendering
│       └── dashboard_widget_container.dart # Drag/resize/edit
│
└── server/                               # Dart Frog backend
    ├── lib/
    │   └── db.dart                       # PostgreSQL connection
    └── routes/
        ├── health.dart                   # Health check
        ├── dashboards/
        │   ├── index.dart                # GET, POST /dashboards
        │   └── [id]/
        │       ├── index.dart            # GET, PUT, DELETE
        │       └── save.dart             # POST widget layout
        └── notes/
            ├── index.dart                # GET, POST /notes
            └── [id]/
                └── index.dart            # PUT, DELETE
```

---

## Database Schema

PostgreSQL with UUID primary keys and JSONB for widget flexibility:

```sql
CREATE TABLE dashboards (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name VARCHAR(255) NOT NULL,
    layout JSONB,
    created_at TIMESTAMP DEFAULT NOW()
);

CREATE TABLE notes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    dashboard_id UUID NOT NULL REFERENCES dashboards(id) ON DELETE CASCADE,
    content TEXT NOT NULL,
    created_at TIMESTAMP DEFAULT NOW()
);
```

**Design Decisions:**
- **JSONB for widgets**: No migrations needed when adding widget types
- **UUID primary keys**: Better for distributed systems, prevents enumeration attacks
- **Cascade deletes**: Maintains referential integrity automatically

---

## Features

### User Features
- Create and manage multiple dashboards
- Add widgets via drag-and-drop or picker dialog
- Move and resize widgets with snap-to-grid
- Edit widget content (notes, timers, charts, checklists)
- Undo/Redo with 20-step history
- Auto-save with visual status indicators
- Search and sort dashboards (name, date)
- Export/import dashboards as JSON
- Per-dashboard notes with timestamps
- Light/dark theme support

### Technical Features
- Debounced auto-save (3-second delay)
- JWT-ready token storage via flutter_secure_storage
- Responsive layout (phone/tablet/desktop)
- Material Design 3 with custom color palette
- Optimistic UI updates with rollback on error
- Real-time chart editing with drag-to-reorder

---

## Installation

### Prerequisites
- Flutter SDK 3.19.0 or later
- Dart 3.0+
- Docker Desktop
- Android Studio / Xcode (for emulators)

### Quick Start

```bash
# 1. Clone repository
git clone https://github.com/itzjackj/flutter-dashboard-builder.git
cd flutter-dashboard-builder

# 2. Start PostgreSQL
docker compose up -d
docker ps  # Verify container running

# 3. Initialize database
docker compose exec db psql -U admin -d dashboard_db

# Run schema (in psql):
CREATE TABLE dashboards (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name VARCHAR(255) NOT NULL,
    layout JSONB,
    created_at TIMESTAMP DEFAULT NOW()
);

CREATE TABLE notes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    dashboard_id UUID NOT NULL REFERENCES dashboards(id) ON DELETE CASCADE,
    content TEXT NOT NULL,
    created_at TIMESTAMP DEFAULT NOW()
);

# 4. Start backend
cd server
dart pub get
dart_frog dev

# 5. Start Flutter app (new terminal)
cd ..
flutter pub get
flutter run --release  # Use release mode for best performance
```

> **Android Emulator Network Note:**  
> Android emulator cannot call `http://localhost`. The app is pre-configured to use `http://10.0.2.2:8080`.  
> For iOS/physical devices, change to `http://localhost:8080` in `lib/api/api_service.dart`.

---

## API Routes

All endpoints follow RESTful conventions:

| Method | Endpoint | Description |
|--------|----------|-------------|
| `GET` | `/health` | Health check with database status |
| `GET` | `/dashboards` | List all dashboards |
| `POST` | `/dashboards` | Create dashboard |
| `GET` | `/dashboards/:id` | Get dashboard with widgets |
| `PUT` | `/dashboards/:id` | Update dashboard name |
| `DELETE` | `/dashboards/:id` | Delete dashboard (cascades to notes) |
| `POST` | `/dashboards/:id/save` | Save widget layout (JSONB) |
| `GET` | `/notes?dashboard_id=:id` | Get notes for dashboard |
| `POST` | `/notes` | Create note |
| `PUT` | `/notes/:id` | Update note |
| `DELETE` | `/notes/:id` | Delete note |

**Response Standards:**
- Success: `200 OK`, `201 Created`, `204 No Content`
- Client Errors: `400 Bad Request`, `404 Not Found`
- Server Errors: `500 Internal Server Error`

---

## What This Demonstrates

**Advanced Flutter UI** — Custom drag-and-drop without third-party libraries  
**Complex State Management** — Riverpod with undo/redo and auto-save  
**Backend API Design** — RESTful Dart Frog server with proper HTTP semantics  
**Database Modeling** — PostgreSQL with JSONB for flexible schemas  
**Production Patterns** — Environment variables, error handling, resource cleanup  
**Performance Optimization** — Debouncing, throttling, release mode optimization

---

## Authentication Architecture

**Current Implementation:** JWT-ready authentication with backend routes stubbed for demo purposes.

The auth system intentionally focuses on dashboard features:
- Frontend implements complete auth flow (login/register UI, token storage)
- JWT tokens stored securely via `flutter_secure_storage`
- Backend routes return mock success to demonstrate integration architecture

**Production Migration Path:**
- Implement `POST /auth/login` and `POST /auth/register` routes in backend
- Add JWT token generation with secret key from environment variables
- Add middleware for route protection and token validation
- Replace mock delays in `auth_provider.dart` with real API calls

This architecture demonstrates proper separation of concerns and is production-ready with minimal backend additions.

---

## Performance Notes

### Debug vs Release Mode
Debug mode includes DevTools instrumentation causing significant frame drops. Always test performance with:

```bash
flutter run --release  # 10-20x faster than debug
```

### Android Emulator Optimization
For best emulator performance:
- Graphics: "Hardware - GLES 2.0"
- RAM: 4GB minimum
- Device: Pixel 6 with API 33
- Alternative: Use real Android device via USB

### Undo/Redo Optimization
JSON serialization for deep cloning can be expensive on large dashboards. Optimizations applied:
- History only pushed on config changes (not position updates)
- Debounced to maximum 2 pushes per second
- Capped at 20 steps to prevent memory bloat

---

## Future Enhancements

- [ ] Real authentication with JWT backend implementation
- [ ] Collaborative editing via WebSockets
- [ ] Cloud sync across devices
- [ ] Widget marketplace with plugin system
- [ ] PDF export for dashboard reports
- [ ] Keyboard shortcuts (arrows for positioning, Delete for removal)
- [ ] Widget templates for common use cases
- [ ] External API/CSV data connections for charts
- [ ] Touch gesture optimization for mobile
- [ ] Screen reader support and high-contrast themes

---

## Development Commands

```bash
# Frontend
flutter pub get              # Install dependencies
flutter run --release        # Run (fast mode)
flutter build apk --release  # Build APK
flutter analyze              # Static analysis
flutter test                 # Run tests

# Backend
cd server
dart_frog dev                # Dev server with hot reload
dart_frog build              # Production build
dart test                    # Run tests

# Database
docker compose up -d         # Start PostgreSQL
docker compose down          # Stop all services
docker logs -f <container>   # View logs
```

---

## Author

**Jack Jalandoni**  
[GitHub](https://github.com/itzjackj) • [LinkedIn](https://www.linkedin.com/in/jack-jalandoni-7813b03a6/)

---

## License

This project is open source and available under the [MIT License](LICENSE).

---

## Acknowledgments

- **Dart Frog**: Minimalist backend framework with excellent hot reload
- **Riverpod**: Type-safe state management with testability
- **Material Design 3**: Beautiful, accessible UI components
- **PostgreSQL**: Robust relational database with JSONB support