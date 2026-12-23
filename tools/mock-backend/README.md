# Mock del backend

Servidor Python sin dependencias que implementa el contrato de `webservice.php`
(`o`, `f=json`, `m=am`, filtros) y sirve dos MP3 y una carátula de prueba.

```bash
python3 tools/mock-backend/server.py 8787
cd idcmusic && fvm flutter run --dart-define=API_BASE=http://10.0.2.2:8787   # emulador Android
cd idcmusic && fvm flutter run --dart-define=API_BASE=http://127.0.0.1:8787  # simulador iOS
```

Casos incluidos: álbum con canciones, álbum vacío, canción sin carátula, canción
con pista 404, y fallos forzados con `__fail=500|html|invalid|slow`.

## Pistas de prueba de sincronía

`python3 gen_test_audio.py` genera `media/test_*.m4a`: tono base distinto por pista y un
**tic cada segundo** (doble en 10, 20, 30…). Sirven para comprobar de oído que el contador,
la pausa, el seek y el cambio de pista coinciden con lo que suena. El mock las expone en el
álbum "Pistas de prueba" y al inicio de "Para ti".
