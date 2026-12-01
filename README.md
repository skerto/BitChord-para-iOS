# BitChord para iOS (iPhone e iPad)

Cliente de YouTube Music em SwiftUI, com visual inspirado no Apple Music, escrito do zero
com base na descrição pública do [BitChord](https://github.com/kushagrasinghx/BitChord).
O BitChord original é Kotlin/Android e usa o NewPipeExtractor (JVM), que não roda no iOS;
por isso esta versão tem um cliente próprio em Swift.

> **Este código nunca foi compilado.** Foi escrito em um ambiente sem Mac/Xcode.
> Espere ajustes pequenos no primeiro build.

## Como compilar (Mac com Xcode 15+)

```bash
brew install xcodegen
cd BitChordiOS
xcodegen generate
open BitChordiOS.xcodeproj
```

No Xcode: escolha seu *Team* em *Signing & Capabilities*, troque o `bundleIdentifier`
em `project.yml` (`com.example.bitchord`) e rode no iPhone/iPad ou no simulador.
Para ouvir com a tela bloqueada, teste em um aparelho real.

## O que já faz

- Busca e reprodução de músicas do YouTube Music (áudio AAC).
- Reprodução em segundo plano, tela de bloqueio, fones, AirPlay e CarPlay-ready via `MPRemoteCommandCenter`.
- iPhone: barra de abas + mini player translúcido + tela "Tocando agora" com capa grande,
  fundo desfocado, barra de progresso e favoritos.
- iPad: barra lateral (`NavigationSplitView`), layout adaptável e Split View/Slide Over.
- Redes: Wi‑Fi, dados móveis, VPN. Em dados móveis ou "modo de dados reduzidos" o app
  escolhe automaticamente um bitrate menor; espera a rede voltar, tenta de novo com recuo
  e mostra aviso "Sem conexão".
- Favoritos e histórico salvos no aparelho.
- Aviso de atualização via Releases do GitHub (veja abaixo).

## Limitações e decisões que você precisa conhecer

**1. API do YouTube não oficial.** O app usa a API interna ("Innertube"). Ela muda sem aviso;
quando buscas ou reprodução quebrarem, atualize as versões de cliente no topo de
`Sources/Core/YouTubeClient.swift`. Isso também viola os Termos de Serviço do YouTube,
então use por sua conta e risco.

**2. Atualização automática no iOS não existe fora da loja.** O iOS só atualiza apps via
App Store/TestFlight (conta Apple Developer paga) ou por fontes como AltStore/SideStore.
Aqui o app apenas detecta uma Release nova e abre a página dela. Para ativar, preencha
`UpdateRepo` em `project.yml` com `dono/repositorio` e publique Releases com tag `v1.0.1` etc.
Um app com YouTube não oficial e licença GPL provavelmente não será aceito na App Store.

**3. "iPhone Duo" não existe.** Assumi que você quis dizer o Surface Duo (Android dobrável),
que seria tratado no app Android. O código iOS cobre iPhone e iPad.

**4. Android 4.0 não é viável com o app Android atual.** Compose e Media3 exigem Android 5.0
(API 21), e o TLS 1.2 que o YouTube exige falha no 4.x. A meta realista é **API 21 até o
Android mais recente**. **O código Android do BitChord não foi alterado**: para isso é preciso
clonar o repositório (não consegui neste ambiente), ajustar `minSdk` no módulo `:app` e
incluir um atualizador de APK que consulte as Releases.

**5. Licença.** O BitChord original é GPL-3.0. Este código é uma reescrita independente e não
copia o dele, mas se você aproveitar trechos do original, o projeto derivado também deve ser GPL-3.0.

## Estrutura

```
project.yml                  # definição do projeto (XcodeGen)
Sources/BitChordApp.swift    # ponto de entrada
Sources/Core/                # YouTubeClient, PlayerManager, NetworkMonitor, LibraryStore, UpdateChecker
Sources/UI/                  # RootView, HomeView, SearchView, LibraryView, NowPlayingView, Components
```

## Próximos passos sugeridos

Letras sincronizadas (LRCLIB), downloads offline, fila editável, crossfade, login Google,
cor dinâmica extraída da capa e widget de tela de bloqueio.
