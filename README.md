# FishCam 🎣

**Dashcam de pesca para iPhone 15** diseñada para usar en un arnés de pecho sin tocar la pantalla.

## Funciones incluidas

* **Modo Dashcam (Pre-grabación):** guarda continuamente los últimos **0, 5, 10 o 15 segundos** en un buffer circular ligero (codificado por hardware, sin llenar la RAM). Cuando dices *"lo tengo"*, conserva esos segundos previos y sigue grabando sin cortes.
* **Control por voz 100 % offline en español:**
  * Di **«lo tengo»** → empieza a grabar (incluyendo la picada previa) y suena un pitido + vibración.
  * Di **«parar»** → detiene la grabación, une el pre-buffer con el vídeo sin pérdida de calidad y lo guarda automáticamente en el álbum **FishCam** de **Fotos**.
  * Ambas frases son personalizables en Ajustes.
* **Lente 0,5x y 1x + Estabilización cinemática:** cambio rápido entre ultra gran angular (`0,5x`, ideal para arnés de pecho) y `1x`.
* **Calidad y orientación configurables:** `1080p 30 fps` (recomendado), `1080p 60 fps` o `720p 30 fps` (máxima batería), en orientación Automática, Horizontal o Vertical.
* **Modo Arnés (Pantalla negra OLED + Bloqueo táctil):** apaga los píxeles OLED y baja el brillo al mínimo para ahorrar batería y evitar toques con la ropa o salpicaduras. Se sale manteniendo pulsado 1,2 s.
* **Respaldo para días de mucho viento:** también puedes iniciar y parar pulsando los **botones de volumen** o un **disparador Bluetooth** barato de muñeca.
* **Límite de seguridad:** auto-parada configurable (2, 5, 10 min o sin límite) por si se te olvida decir *"parar"*.

---

## Cómo compilar e instalar en iPhone 15 desde Windows (0 €)

### Paso 1: Generar `FishCam.ipa` gratis en GitHub Actions
1. Crea un repositorio en GitHub y sube esta carpeta `FishCam`.
2. Ve a la pestaña **Actions** de tu repositorio en GitHub.
3. Entra en el workflow **Build FishCam IPA** (se ejecuta solo al subir, o pulsa **Run workflow**).
4. Cuando termine (~2–3 minutos), descarga el archivo **FishCam-IPA** al final de la página y descomprime `FishCam.ipa`.

### Paso 2: Instalar `FishCam.ipa` en tu iPhone 15

Tienes dos opciones gratuitas en Windows:

#### Opción A: Sideloadly (la más rápida para probar hoy)
1. Instala **iTunes** (versión web de Apple, no Microsoft Store) y **Sideloadly** en Windows.
2. Conecta tu iPhone 15 por cable USB y pulsa *Confiar en este ordenador*.
3. Arrastra `FishCam.ipa` a Sideloadly, escribe tu Apple ID y pulsa **Start**.
4. En el iPhone ve a **Ajustes → General → VPN y gestión de dispositivos** y confía en tu perfil de desarrollador.
5. *(Si te lo pide iOS 17/18)* Activa el **Modo de desarrollador** en **Ajustes → Privacidad y seguridad → Modo de desarrollador**.

#### Opción B: SideStore (la más cómoda a largo plazo)
* Se configura una sola vez desde Windows siguiendo la guía oficial de [SideStore](https://sidestore.io/).
* A partir de ahí, descargas `FishCam.ipa` en el propio iPhone, lo abres con SideStore y la app se **renueva sola cada semana por Wi-Fi sin encender el PC**.

### Consejo para voz 100 % sin cobertura
Antes de ir al río o al mar, asegúrate de tener el dictado en español descargado en tu iPhone:
**Ajustes → General → Teclado → Activar Dictado (Español)**.
