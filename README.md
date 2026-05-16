# Detector de Bordas

Aplicativo Flutter que captura uma imagem pela câmera do celular,
gera uma versão em tons de cinza e aplica detecção de bordas pelo
operador de Sobel. Permite ainda salvar a imagem processada,
alternar entre as visualizações, registrar metadados de captura
e ajustar o threshold de binarização em tempo real via slider.

**Disciplina:** Laboratório de Programação Mobile
**Curso:** Ciência da Computação — CESUPA

---

## Funcionalidades implementadas

### Base (7,0 pontos)
- [x] Projeto Flutter configurado e rodando no Android
- [x] Captura de imagem pela câmera (`image_picker`)
- [x] Conversão para tons de cinza (luminância ITU-R BT.601, **implementada manualmente**)
- [x] Detecção de bordas (operador de **Sobel**, **implementado manualmente**)

### Adicionais (até +3,0 pontos)
- [x] Alternância entre as três visualizações (original / cinza / bordas)
- [x] Informações sobre o processamento exibidas em tela (técnica, tempo, threshold)
- [x] Salvar a imagem processada localmente no dispositivo
- [x] Registro automático de data, hora e localização GPS de cada captura
- [x] Slider de threshold com atualização em tempo real

---

## Características visuais

- **Paleta azul** (Material Blue 800 — `#1565C0`) aplicada de forma
  consistente em AppBar, botões, slider, ícones ativos e destaques.
- **Layout responsivo**: o mesmo código se adapta automaticamente a
  celular (retrato), celular grande (paisagem) e tablet, usando
  `LayoutBuilder`, `MediaQuery` e `ConstrainedBox`.
  - Mobile retrato: layout em coluna.
  - Tablet / paisagem (largura ≥ 700dp): imagem e painel de
    informações lado a lado.
  - Largura máxima limitada em telas grandes para evitar conteúdo
    esticado.

---

## Como rodar

### Pré-requisitos
- Flutter SDK ≥ 3.16 (Dart ≥ 3.3)
- Android Studio com SDK Android configurado
- Dispositivo Android físico (recomendado) ou emulador com câmera

### Passos

```bash
# 1. Entrar na pasta do projeto
cd detector_bordas

# 2. Criar a estrutura Android nativa (se for clonagem limpa)
flutter create . --platforms=android

# 3. Instalar dependências
flutter pub get

# 4. Rodar
flutter run
```

> **Importante:** depois do `flutter create .`, abra
> `android/app/src/main/AndroidManifest.xml` e garanta que ele
> mantém as permissões de **câmera** e **localização** já
> incluídas neste repositório. Também suba o `minSdkVersion` para
> **21** em `android/app/build.gradle` se ainda não estiver.

---

## Arquitetura

```
lib/
├── main.dart                     entry point + tema azul
├── helpers/
│   └── breakpoints.dart          regras de layout responsivo
├── models/
│   └── capture_data.dart         bundle de imagem + metadados
├── services/
│   ├── image_processor.dart      cinza, Sobel, threshold (em isolate)
│   ├── location_service.dart     GPS com tratamento de permissão
│   └── storage_service.dart      persistência local (PNG no app dir)
└── screens/
    ├── home_screen.dart          captura
    ├── result_screen.dart        alternância + info + salvar
    └── threshold_screen.dart     slider em tempo real
```

---

## Decisões técnicas

### Por que `image_picker` e não `camera`
A atividade pede apenas capturar a foto. `image_picker` resolve
isso em uma linha, sem complexidade de preview manual.

### Algoritmos implementados manualmente
A biblioteca `image` já tem helpers prontos para cinza e Sobel.
Foram evitados de propósito: a atividade pontua a **implementação**
dos algoritmos, não o uso de helpers.

- **Tons de cinza:** luminância ITU-R BT.601
  `Y = 0.299·R + 0.587·G + 0.114·B`. Mais perceptivamente fiel
  que a média simples dos canais.
- **Detecção de bordas:** operador de **Sobel** — dois kernels 3×3
  (`Gx` e `Gy`), magnitude `√(Gx² + Gy²)`, binarização por
  threshold (padrão 100).

### Performance
Todo o processamento pesado roda em **isolate** via `compute()`.
A UI nunca trava. Na tela de threshold, o mapa de magnitudes Sobel
é calculado uma única vez ao abrir a tela; o slider só re-aplica
o threshold, que é uma operação O(n) barata. Um debounce de 50ms
evita flood durante o arrasto.

### Responsividade
Três técnicas combinadas:

1. **`LayoutBuilder`** decide entre layout vertical (mobile) e
   horizontal (tablet/landscape) a cada rebuild.
2. **`ConstrainedBox` com `maxWidth`** centraliza o conteúdo em
   tablets em vez de esticá-lo de borda a borda.
3. **`SafeArea` + `SingleChildScrollView`** garantem que o
   conteúdo nunca dê overflow e respeite notches/barras do
   sistema.

### Persistência
A imagem é salva no `ApplicationDocumentsDirectory` do app,
dentro da subpasta `detector_bordas/`. Cada arquivo recebe um
timestamp em milissegundos para evitar colisão. Atende
"localmente no dispositivo" sem dependência de plugin extra de
galeria.

### Localização
Capturada no momento do clique em "Abrir câmera". Se o usuário
negar a permissão, o app continua funcionando normalmente — a
captura segue e a tela de resultado mostra a mensagem de erro
em vez do GPS.

---

## Limitações conhecidas

- Sobel em imagens muito grandes (≥ 4000px de lado) pode levar
  alguns segundos. `image_picker` está configurado com
  `imageQuality: 85` para mitigar.
- Salvar diretamente na galeria do dispositivo exigiria o pacote
  `saver_gallery` (ou similar). A versão atual salva apenas no
  diretório de documentos do app.
- Sobel sem pré-filtro Gaussiano captura algum ruído em foto de
  celular. Funciona para a atividade, mas um blur prévio melhoraria.
