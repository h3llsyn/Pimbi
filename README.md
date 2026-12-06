# 🍎 Pimbi

**Foque. Trabalhe. Conquiste.**

O **Pimbi** é um aplicativo de foco e produtividade para Android, desenvolvido em Flutter e baseado na técnica Pomodoro. Ele ajuda a organizar períodos de concentração e descanso, acompanhar sessões concluídas e manter uma rotina mais leve — com a companhia de uma maçãzinha chamada Pimbi. 🍎

> Projeto em desenvolvimento. Funcionalidades, telas e estrutura podem mudar conforme a evolução do aplicativo.

---

## ✨ O que o Pimbi oferece

### ⏱️ Foco e pausas
- Timer Pomodoro com controles para iniciar, pausar, abandonar e avançar a sessão.
- Pausas curtas e longas.
- Ciclos de foco acompanhados durante a rotina.
- Duração dos timers personalizável nas configurações.
- Som próprio do Pimbi ao concluir os timers.

### 📊 Acompanhamento
- Histórico de sessões realizadas.
- Estatísticas de produtividade e tempo dedicado ao foco.
- Organização das sessões por período.

### 👤 Conta e perfil
- Cadastro e login com e-mail e senha.
- Recuperação de senha.
- Perfil com nome, e-mail e foto.
- Dados da conta e sessões associados ao usuário.

### ⚙️ Preferências
- Configuração do tempo de Pomodoro.
- Configuração das pausas curta e longa.
- Preferências do aplicativo e sons.

---

## 🎨 Identidade visual

A interface do Pimbi combina:
- Vermelho como cor principal.
- Fundos claros e detalhes em tons suaves.
- Cartões arredondados e componentes simples.
- Tipografia Inter.
- Mascote Pimbi e ilustrações próprias.

A proposta é deixar a experiência acolhedora e direta, sem tirar a atenção do que importa: manter o foco.

---

## 🧰 Tecnologias

| Tecnologia | Utilização |
| --- | --- |
| Flutter | Desenvolvimento da interface |
| Dart | Linguagem principal |
| Supabase | Autenticação, dados do perfil, configurações e sessões na nuvem |
| SharedPreferences | Preferências e cache local |
| Google Fonts | Tipografia Inter |
| ScreenUtil | Adaptação de dimensões da interface |
| audioplayers | Reprodução do som de conclusão |
| image_picker | Seleção de foto de perfil |

---

## 📁 Organização do projeto

```text
lib/
├── components/       # Componentes reutilizáveis da interface
├── pages/            # Telas do aplicativo
│   └── tutorialPages/
├── services/         # Integrações e serviços
└── main.dart         # Inicialização e configuração do app

assets/
├── audio/            # Sons do aplicativo
└── images/           # Logos, mascote e ilustrações

supabase/
├── schema.sql        # Estrutura inicial do banco e políticas
└── fix_existing_profiles.sql
```

---

## 🚀 Como executar

### Pré-requisitos
- Flutter instalado e configurado.
- Android Studio ou outro ambiente com Android SDK.
- Um dispositivo Android ou emulador.

Confira a instalação do Flutter:

```bash
flutter doctor
```

### Instalação

Clone o repositório e entre na pasta:

```bash
git clone https://github.com/h3llsyn/Pimbi.git
cd Pimbi
```

Instale as dependências:

```bash
flutter pub get
```

Execute o aplicativo:

```bash
flutter run
```

Para gerar um APK de depuração:

```bash
flutter build apk --debug
```

---

## ☁️ Supabase

O aplicativo utiliza Supabase para autenticação e armazenamento de informações do usuário. A configuração do projeto Flutter fica em:

`lib/services/supabase_config.dart`

Para configurar uma instância própria do Supabase:

1. Crie um projeto no Supabase.
2. Execute o script `supabase/schema.sql` no SQL Editor do projeto.
3. Atualize `pimbiSupabaseUrl` e `pimbiSupabasePublishableKey` em `supabase_config.dart` com os dados do seu projeto.
4. Configure a autenticação por e-mail e o redirecionamento `pimbi://login-callback/` conforme o fluxo do aplicativo.
5. Configure o bucket de Storage `profile-photos` e suas políticas de acesso, conforme o schema.

O app usa uma publishable key, apropriada para aplicações cliente. Nunca coloque uma chave `service_role` no aplicativo ou no repositório.

O arquivo `supabase/fix_existing_profiles.sql` contém ajustes para bases que já possuem registros de perfil; ele não substitui o schema inicial.

---

## 🔊 Áudio

O som de conclusão utilizado pelos timers está em:

`assets/audio/pimbi_pomodoro_complete.wav`

Os arquivos de áudio e imagem são declarados em `pubspec.yaml`.

---

## 🛠️ Desenvolvimento

Antes de enviar alterações, vale conferir a análise estática e os testes:

```bash
flutter analyze
flutter test
```

---

## 🗺️ Próximos passos

O Pimbi continua evoluindo. Melhorias de interface, acessibilidade, acompanhamento de produtividade e novas opções de personalização podem entrar nas próximas versões.

---

## ❤️ Sobre

O Pimbi nasceu como um projeto de aprendizado em desenvolvimento mobile com Flutter e cresceu para se tornar um aplicativo de foco com identidade própria.

**Foque. Trabalhe. Conquiste.** 🍎
