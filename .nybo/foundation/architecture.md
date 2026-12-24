# Architecture — Acaplayer

## Stack

```mermaid
graph TD
  Browser([Browser]) --> FE
  FE["Flutter"] --> API
  API["Node.js"] --> DB
  DB[("SharedPreferences + archivos JSON en documentos de la app")]
  API --> Auth["ninguna"]
```

## Data Model

```mermaid
erDiagram
  Song {
    string songid
    string title
    string author
    string url
    string pic
    string name_collection
    string idCollection
    string tags
    string choralHint
  }
  Collection {
    string id
    string name_collection
    string fullname
    string path_image
    string release_date
  }
  Author {
    string id
    string fullname
    string path_image
  }
  Tag {
    string id_tag
    string name_tag
  }
  Playlist {
    string id
    string name
    string songs
  }
  HistoryEntry {
    string songid
    string playedAt
    string listened
  }
  SongNote {
    string songid
    string text
  }
  DailyMessage {
    string day
    string text
    string verse
    string songid
  }
  ChoralTrack {
    string voice
    string songTitle
  }
```

## Key Decisions

- File structure: feature-based
- Error handling: Result pattern
- Auth model: Auth model: ninguno (app sin cuenta)
