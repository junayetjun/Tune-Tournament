# 🎵 Tune Tournament

A music tournament application built with Flutter and Django that allows users to import their music from Spotify or Apple Music, compare songs in head-to-head matchups, and export their ranked playlists.

## 📱 Screenshots

The application features a modern, intuitive interface. Check out the preview images in the `Previews/` folder:

<table>
  <tr>
    <td><img src="Previews/1.png" width="200"/></td>
    <td><img src="Previews/2.png" width="200"/></td>
    <td><img src="Previews/3.png" width="200"/></td>
  </tr>
  <tr>
    <td><img src="Previews/4.png" width="200"/></td>
    <td><img src="Previews/5.png" width="200"/></td>
    <td><img src="Previews/6.png" width="200"/></td>
  </tr>
  <tr>
    <td><img src="Previews/7.png" width="200"/></td>
    <td><img src="Previews/8.png" width="200"/></td>
    <td><img src="Previews/9.png" width="200"/></td>
  </tr>
  <tr>
    <td><img src="Previews/10.png" width="200"/></td>
    <td><img src="Previews/11.png" width="200"/></td>
    <td><img src="Previews/12.png" width="200"/></td>
  </tr>
  <tr>
    <td><img src="Previews/13.png" width="200"/></td>
    <td><img src="Previews/14.png" width="200"/></td>
    <td><img src="Previews/15.png" width="200"/></td>
  </tr>
  <tr>
    <td><img src="Previews/16.png" width="200"/></td>
    <td><img src="Previews/17.png" width="200"/></td>
    <td><img src="Previews/18.png" width="200"/></td>
  </tr>
</table>

## ✨ Features

- 🔐 **User Authentication**: Secure registration and login with JWT token authentication
- 🎵 **Music Import**: Import songs from Spotify or Apple Music
- 📚 **Music Library**: View and manage your imported songs with filtering options
- 🏆 **Tournament Mode**: Compare songs head-to-head to rank your favorites
- 📊 **Export & Statistics**: Export your ranked playlists and view detailed statistics
- 🎨 **Modern UI**: Beautiful, responsive interface built with Flutter
- 🔄 **Real-time Sync**: Seamless integration between frontend and backend

## 🛠️ Tech Stack

### Frontend
- **Flutter** - Cross-platform mobile framework
- **Provider** - State management
- **HTTP** - API communication
- **JSON Serialization** - Data modeling

### Backend
- **Django** - Python web framework
- **Django REST Framework** - RESTful API
- **JWT Authentication** - Secure token-based auth
- **SQLite** - Development database
- **Swagger/ReDoc** - API documentation

## 📋 Prerequisites

Before running the application, ensure you have the following installed:

- Python 3.8 or higher
- Flutter SDK (latest stable version)
- pip (Python package manager)
- Git

## 🚀 Quick Start

### 1. Clone the Repository

```bash
git clone https://github.com/eiasinprodhan/Tune-Tornament-Flutter-Django.git
cd Tune-Tornament-Flutter-Django
```

### 2. Start the Django Backend

```bash
# Navigate to Django directory
cd Django

# Install dependencies (first time only)
pip install -r requirements.txt

# Run migrations (first time only)
python manage.py migrate

# Start the development server
python manage.py runserver
```

The backend will be available at: `http://127.0.0.1:8000/`

**API Documentation:**
- Swagger UI: http://127.0.0.1:8000/swagger/
- ReDoc: http://127.0.0.1:8000/redoc/

### 3. Run the Flutter App

Open a new terminal:

```bash
# Navigate to Flutter directory
cd Flutter

# Install dependencies (first time only)
flutter pub get

# Generate model code (first time only)
flutter pub run build_runner build --delete-conflicting-outputs

# Run the app
flutter run
```

Or use your IDE (VS Code/Android Studio) to run the application.

## 📱 Using the App

### Create an Account
1. Open the app
2. Navigate to "Create Account"
3. Fill in your email, password, first name, and last name
4. Submit the form

### Import Music
1. Login to your account
2. Navigate to "Import Music"
3. Select your platform (Spotify or Apple Music)
4. Click "NEXT"
5. Your songs will be imported to your library

### Play Tournament
1. Navigate to "Tournament"
2. You'll see 2 songs to compare
3. Click the play button on your preferred song
4. The app will record your vote and show the next matchup
5. Continue until you've ranked all your songs

### View Your Library
- Navigate to "Library" to see all imported songs
- Filter by "All Songs", "Spotify", or "Apple Music"
- Search for specific songs

### Export Your Rankings
- Navigate to "Exports"
- View your statistics
- Export to file or back to your music platform

## 🔌 API Endpoints

### Authentication (`/api/auth/`)
- `POST /api/auth/register/` - Register new user
- `POST /api/auth/login/` - Login (returns JWT tokens)
- `POST /api/auth/login/refresh/` - Refresh access token
- `POST /api/auth/logout/` - Logout
- `GET /api/auth/profile/` - Get user profile
- `PUT /api/auth/profile/` - Update user profile
- `DELETE /api/auth/account/delete/` - Delete account

### Music (`/api/music/`)
- `GET /api/music/library/` - Get user's music library
- `POST /api/music/import/` - Import music from platforms
- `POST /api/music/playback/<action>/` - Playback controls

### Tournaments (`/api/tournaments/`)
- `GET /api/tournaments/matchup/` - Get next matchup
- `POST /api/tournaments/record/` - Record match result

### Exports (`/api/exports/`)
- `GET /api/exports/stats/` - Get export statistics
- `GET /api/exports/songs/` - Export songs to file
- `POST /api/exports/platform/` - Export to platform
- `GET /api/exports/history/` - Get export history

## 🐛 Troubleshooting

### Backend Issues

**"Port already in use":**
```bash
# Windows
netstat -ano | findstr :8000
taskkill /PID <PID> /F

# Linux/Mac
lsof -ti:8000 | xargs kill -9
```

**"Module not found":**
```bash
pip install -r requirements.txt
```

**"Database error":**
```bash
python manage.py migrate
```

### Flutter Issues

**"Connection refused":**
- Ensure Django server is running on port 8000
- Check `baseUrl` in `lib/utils/api/api_config.dart`

**"Build failed":**
```bash
flutter clean
flutter pub get
flutter pub run build_runner build --delete-conflicting-outputs
```

**"401 Unauthorized":**
- Try logging out and back in
- JWT token may have expired (60 minute expiry)

## 📂 Project Structure

```
Tune-Tornament-Flutter-Django/
├── Django/                 # Django backend
│   ├── tunetornament/     # Main Django project
│   ├── apps/              # Django apps (auth, music, tournaments, exports)
│   ├── manage.py          # Django management script
│   └── requirements.txt   # Python dependencies
├── Flutter/               # Flutter frontend
│   ├── lib/              # Flutter source code
│   │   ├── models/       # Data models
│   │   ├── providers/    # State management
│   │   ├── screens/      # UI screens
│   │   ├── services/     # API services
│   │   ├── utils/        # Utilities
│   │   └── widgets/      # Reusable widgets
│   └── pubspec.yaml      # Flutter dependencies
├── Previews/             # Application screenshots (18 images)
├── QUICK_START.md        # Quick start guide
├── INTEGRATION_SUMMARY.md # Integration documentation
├── DEMO_SONGS.md         # Demo songs information
└── README.md             # This file
```

## 🔧 Configuration

### Backend Configuration
- **Database**: SQLite (development) - configured in `Django/tunetornament/settings.py`
- **CORS**: Enabled for all origins in development mode
- **JWT Token Expiry**: 60 minutes (configurable)

### Frontend Configuration
- **API Base URL**: `http://127.0.0.1:8000` - configured in `Flutter/lib/utils/api/api_config.dart`
- To change the backend URL, update the `baseUrl` constant

## 📝 Development Notes

- The backend currently uses mock data for Spotify/Apple Music integration
- To use real APIs, update credentials in the `.env` file
- JWT tokens automatically refresh when expired
- All API responses follow REST conventions
- CORS is enabled for all origins in development mode

## 🎯 Current Status

### ✅ Fully Implemented
- User authentication (register, login, logout, profile)
- Music library (view, search, filter)
- Music import (Spotify/Apple Music with mock data)
- Tournament matchups and voting system
- Export statistics and history
- JWT token management with auto-refresh

### ⚠️ Needs Testing
- Profile image upload
- File export downloads
- Platform export to Spotify/Apple Music
- Advanced search functionality
- Music player integration

## 🚧 Future Enhancements

1. **Real API Integration**: Replace mock data with actual Spotify/Apple Music APIs
2. **Music Player**: Integrate audio playback with preview URLs
3. **Advanced Search**: Implement comprehensive search across all screens
4. **Offline Support**: Cache data for offline access
5. **Social Features**: Share rankings with friends
6. **Analytics**: Detailed listening statistics and insights
7. **Playlist Management**: Create and manage custom playlists
8. **Testing**: Comprehensive unit and integration tests

## 📄 License

This project is licensed under the MIT License - see the LICENSE file for details.

## 👨‍💻 Author

**Eiasin Prodhan**
- GitHub: [@eiasinprodhan](https://github.com/eiasinprodhan)

## 🤝 Contributing

Contributions, issues, and feature requests are welcome! Feel free to check the issues page.

## 📞 Support

If you have any questions or need help, please open an issue on GitHub.

---

**Note**: This application is currently in development. The Spotify and Apple Music integrations use mock data. For production use, you'll need to configure real API credentials.
