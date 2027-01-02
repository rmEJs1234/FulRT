# FulRT

**Ray tracing shaders for Minecraft Java Edition.** Sunlight, shadows, lamps, reflections and bounced light are all traced with rays. With an NVIDIA RTX card, the optional mod adds NVIDIA DLSS Ray Reconstruction and runs the rays on RT cores. It also adds AMD FSR.

[![Watch the trailer](media/preview.webp)](https://rmejs1234.github.io/FulRT/media/FulRT_trailer_v28.7.mp4)

**[▶ Watch the trailer with sound](https://rmejs1234.github.io/FulRT/media/FulRT_trailer_v28.7.mp4)** (82 seconds) · [Full quality](../../releases/download/v28.7/FulRT_trailer_1440p.mp4) (547 MB) · [First trailer](https://rmejs1234.github.io/FulRT/media/FulRT_trailer.mp4) · **[Download the latest version](../../releases/latest)** · [All versions](../../releases) · [한국어](#한국어)

| | |
|---|---|
| ![Cherry trees in ray traced sunlight](media/cherry.jpg) | ![Coloured light through stained glass](media/cathedral.jpg) |
| ![A mirror made of smooth quartz](media/mirror.jpg) | ![A mirror facing the sunset](media/seamirror.jpg) |
| ![The End](media/end.jpg) | ![The Nether](media/nether.jpg) |

> [!NOTE]
> **Made with AI.** FulRT was made using Claude, an AI by Anthropic: the code, this page, and the trailers. The music of the new trailer was made with Suno, that of the first one with Claude. If you don't like AI, please don't use it.

## Features

- Ray traced shadows of the sun, the moon, torches, lanterns, lava and other lights, also for mobs and players
- Light that bounces off coloured walls and takes the colour of stained glass
- Reflections on water, glass and metal. Smooth quartz is a real mirror
- Glowing blocks shine in the colour of their own texture, also with resource packs
- Mob eyes that glow in the dark, and caves that are really dark
- Light bent by real waves on the sea floor, and air that glows around torches and lanterns
- Volumetric clouds, light beams, rain that lights up around lamps, lightning, aurora, a moon with phases
- New skies for the End, a new Nether portal and End portal
- Blocks stay blocky: no smoothing and no raised textures

## Requirements

- Minecraft Java Edition 26.3 with Iris 1.12.3, or 26.4 / 26.4.1 with Iris 1.12.5 (tested on 26.3 and 26.4.1)
- Fabric and Sodium
- For DLSS and RT cores: 64-bit Windows, an NVIDIA RTX graphics card and the FulRT DLSS mod
- For AMD FSR: 64-bit Windows and the same mod

## Install

1. Download `FulRT_v29.4.zip` from the [latest release](../../releases/latest) and put it into the `shaderpacks` folder. Do not unzip it.
2. Optional, for DLSS or AMD FSR: put `fulrt-dlss-1.2.3.jar` into the `mods` folder. Remove any older version of the mod first.
3. In the game, open Video Settings > Shader Packs and choose FulRT.

With the mod, DLSS or AMD FSR can be chosen in the shader settings, and the F3 screen shows which one is running. AMD picks the version of FSR: FSR 4 on Radeon cards that support it, FSR 3.1 on others. Without the mod the pack uses its own upscaler. That one works on the principle of FSR 3 and contains no AMD code.

If it runs slowly, lower *Resolution of the rays* under *Quality and speed* in the shader settings first.

## Good to know

- It is heavy. If it is too slow, turn off Ray tracing at the top of the shader settings: a shadow map and what is on the screen then stand in for the rays. On an RTX 5080 at 1440p it ran at about 65 FPS without the mod in a modded test world.
- Tested on an NVIDIA RTX 5080 only. AMD and Intel graphics cards have not been tested in the game, and **FSR 4 has never been tested**. On the RTX 5080, FSR 3.1.6 looks and runs about the same as the upscaler of the pack.
- Rays reach 128 blocks to each side of the camera and 64 up and down. Farther away, sunlight follows a height map of the land, so trees and mountains still throw shadows, and the rest is the normal light of the game. More than 128 blocks to the side that needs the mod 1.2.1.
- The pack was called VoxelRT before v25.2. All versions here carry the new name. The internal id of the mod is still `voxelrt-dlss`, so that packs and mods of different versions keep working together.

## Rights and credits

- **Do not redistribute FulRT.** No reuploads, no modified versions, no files in modpacks. Please link to this page instead. Screenshots and videos are fine. See the [license](LICENSE.txt).
- The mod contains NVIDIA DLSS, which is under the NVIDIA RTX SDKs License. The license and notices are inside the jar. This software contains source code provided by NVIDIA Corporation. NVIDIA and DLSS are trademarks of NVIDIA Corporation. FulRT is not made or endorsed by NVIDIA.
- Since version 1.2.0 the mod also contains AMD FSR (FidelityFX SDK 2.4.0), unchanged, under the license of the AMD FSR SDK. The license and notices are inside the jar. AMD, Radeon and FidelityFX are trademarks of Advanced Micro Devices, Inc. FulRT is not made or endorsed by AMD.
- Moon imagery: [NASA's Scientific Visualization Studio, CGI Moon Kit](https://svs.gsfc.nasa.gov/4720). NASA does not endorse this project.
- Music in the trailer: made with Suno for FulRT. Music in the first trailer: written for FulRT, played with instruments from [VSCO 2 Community Edition](https://github.com/sgossner/VSCO-2-CE) (CC0).
- Not an official Minecraft product. Not approved by or associated with Mojang or Microsoft.

---

## 한국어

**마인크래프트 자바 에디션용 레이트레이싱 쉐이더.** 햇빛, 그림자, 램프 빛, 반사, 벽에 튕긴 빛을 전부 광선으로 계산해요. NVIDIA RTX 그래픽카드가 있으면 모드를 같이 넣어서 NVIDIA DLSS와 RT 코어도 쓸 수 있어요. AMD FSR도 모드에 들어 있어요.

**[▶ 트레일러 보기](https://rmejs1234.github.io/FulRT/media/FulRT_trailer_v28.7.mp4)** · [원본 화질로 받기](../../releases/download/v28.7/FulRT_trailer_1440p.mp4) (547MB) · [첫 번째 영상](https://rmejs1234.github.io/FulRT/media/FulRT_trailer.mp4) · **[최신 버전 받기](../../releases/latest)** · [모든 버전](../../releases)

> [!NOTE]
> **AI로 만들었어요.** FulRT는 Anthropic의 AI인 클로드(Claude)를 이용해서 만들었어요. 코드, 이 설명글, 영상까지요. 새 트레일러 음악은 Suno로, 첫 번째 영상 음악은 클로드로 만들었어요. AI가 싫으면 사용하지 말아 주세요.

### 필요한 것

- 마인크래프트 자바 26.3 + Iris 1.12.3, 또는 26.4 / 26.4.1 + Iris 1.12.5 (26.3과 26.4.1에서 테스트했어요)
- Fabric, Sodium
- DLSS와 RT 코어를 쓰려면: 64비트 윈도우, NVIDIA RTX 그래픽카드, FulRT DLSS 모드
- AMD FSR을 쓰려면: 64비트 윈도우, 같은 모드

### 설치

1. [최신 버전](../../releases/latest)에서 `FulRT_v29.4.zip`을 받아 `shaderpacks` 폴더에 넣어요. 압축은 풀지 마세요.
2. DLSS나 AMD FSR을 쓰려면 `fulrt-dlss-1.2.3.jar`를 `mods` 폴더에 넣어요. 예전 버전 모드는 먼저 빼야 해요.
3. 게임에서 비디오 설정 > 쉐이더팩을 열고 FulRT를 골라요.

모드를 넣으면 쉐이더 설정에서 DLSS와 AMD FSR 중에 고를 수 있어요. 지금 뭐가 도는지는 F3 화면에 나와요. FSR 버전은 AMD 파일이 골라요. 지원하는 라데온이면 FSR 4, 아니면 FSR 3.1이에요.

모드 없이도 돼요. 그때는 FSR 3와 같은 원리로 직접 만든 업스케일을 써요. 느리면 쉐이더 설정에서 `RT_RENDER_SCALE`부터 낮춰 보세요.

### 알아둘 것

- 무거운 쉐이더예요. 너무 느리면 쉐이더 설정 맨 위의 레이트레이싱을 끄세요. 광선 대신 쉐도우 맵이랑 화면에 보이는 것으로 비슷하게 그려요. RTX 5080, 1440p, 모드를 여러 개 넣은 월드에서 DLSS 모드 없이 65 FPS 정도 나왔어요.
- NVIDIA RTX 5080에서만 테스트했어요. AMD와 인텔 그래픽카드는 게임에서 확인하지 못했고, **FSR 4는 한 번도 테스트하지 못했어요**.
- v25.2 전까지 이름은 VoxelRT였어요. 여기 있는 버전은 전부 새 이름으로 바꿨어요.

### 재배포 금지

**허락 없이 다른 곳에 다시 올리지 마세요.** 고친 버전을 올리거나 모드팩에 파일을 넣는 것도 안 돼요. 대신 이 페이지 링크를 공유해 주세요. 스크린샷과 영상은 올려도 돼요. 자세한 건 [라이선스](LICENSE.txt)에 있어요.
