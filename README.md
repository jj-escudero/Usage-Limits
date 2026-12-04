# Usage Limits

Proyecto de macOS en Swift 6 con aplicación y widget WidgetKit (macOS 14 o posterior).

## Abrir y ejecutar

1. Abre `UsageLimits.xcodeproj` en Xcode.
2. En Signing & Capabilities de **UsageLimits** y **UsageLimitsExtension**, selecciona tu equipo Apple y configura el mismo App Group en ambos. Si cambias `B9BHHLUPY7.com.jjescudero.usagelimits`, actualiza también `Shared/Usage.swift` y ambos archivos de entitlements. Este identificador macOS usa el prefijo del equipo configurado; si utilizas otro equipo, sustituye también el prefijo por su Team ID en ambos entitlements y en Shared/Usage.swift.
3. Selecciona el esquema UsageLimits y pulsa Run.
4. En el escritorio de macOS, clic derecho > Editar widgets, busca **Estado actual** y añádelo.
5. Para datos reales instala Codex CLI. Pulsa **Conectar cuenta de OpenAI** en la app y completa el inicio de sesión en el navegador; después se actualizarán los datos. El botón inicial del widget abre la aplicación. La app busca Codex automáticamente en el PATH de la aplicación y en ubicaciones habituales, incluidas instalaciones de Homebrew, npm, Volta y nvm. Si está instalado en otra ubicación, puede que la app no lo encuentre: el PATH de macOS para aplicaciones gráficas puede ser distinto al de Terminal.

La app consulta `account/rateLimits/read` mediante `codex app-server` con tu sesión de Codex. No pide ni almacena contraseñas. Los datos se comparten con el widget mediante App Groups.

Al abrir la app, esta registra un agente de inicio de sesión de macOS, incluido dentro de la app, que permanece activo e intenta consultar Codex cada 20 segundos incluso después de salir de la aplicación. El botón de recarga del widget solicita una consulta al agente sin abrir la app. Instala la app completa en Aplicaciones y ábrela una vez; si macOS solicita autorización, actívala en Ajustes del Sistema > General > Ítems de inicio y extensiones. Se puede desactivar desde esos ajustes. Si falla una consulta, se conserva el último resultado correcto. macOS puede retrasar las ejecuciones y las actualizaciones visuales de WidgetKit; no se ejecutan durante el reposo ni sin sesión de usuario iniciada.

Las ventanas se identifican por duración. Si OpenAI no devuelve la ventana de 5 horas, se oculta; la semanal aparece como no disponible. El dato mensual no está implementado y se oculta: no se infiere a partir de los créditos ni del uso de tokens. Los porcentajes indican saldo restante; los límites de otros productos o modelos pueden ser distintos.

## Arquitectura

Las rutas de esta sección son relativas a la carpeta del proyecto.

Las capas están separadas en carpetas físicas y grupos de Xcode: `App/View`, `App/ViewModel`, `App/UseCase`, `App/Repository` y `App/DataSource`. `Shared` contiene el modelo compartido y la localización; `Widget` y `Agent` contienen sus respectivos puntos de entrada.

La aplicación sigue MVVM con dependencias inyectables y contratos:

- **Presentación**: `MainView` y `BackgroundMenu` observan `UsageViewModelProtocol`; `UsageViewModel` publica el estado con Combine y expone acciones a SwiftUI. El punto de entrada construye el modelo concreto porque `@StateObject` necesita un tipo observable concreto.
- **Casos de uso**: `UsageUseCasesProtocol` define las operaciones de sesión, lectura y actualización, con `UsageUseCases` como implementación.
- **Repositorio**: `UsageRepository` es el contrato de dominio y `DefaultUsageRepository` coordina las fuentes remota y local. La app y el agente comparten la misma implementación.
- **Fuentes de datos**: `UsageRemoteDataSource` usa Codex CLI a través de `CodexUsageDataSource`; `UsageLocalDataSource` comparte el resultado mediante `AppGroupUsageDataSource`. `BackgroundAgentManaging` encapsula el registro del agente de macOS.
- **Concurrencia**: las operaciones de Codex son asíncronas con `async/await`; la ejecución bloqueante de `Process` queda confinada a la fuente remota. Combine se utiliza para observar el estado de interfaz, no para envolver operaciones puntuales en suscripciones innecesarias.

El widget y el App Intent siguen siendo extensiones de WidgetKit: leen los datos compartidos y solicitan al agente una actualización sin abrir la app. `Tests/UsageArchitectureTests.swift` contiene comprobaciones independientes con fuentes simuladas, sin iniciar sesión ni contactar con Codex.

## Textos y localización

Las rutas de esta sección son relativas a la carpeta del proyecto.

Los textos visibles de la app y del widget se mantienen en `Shared/es.lproj/Localizable.strings`. `Shared/Localization.swift` agrupa las claves utilizadas desde Swift y los formatos con parámetros. Para añadir un texto, incorpora una clave en la tabla y accede a ella a través de `L10n`; los títulos de App Intents y la configuración del widget utilizan directamente claves de la misma tabla, ya que WidgetKit extrae esos metadatos durante la compilación. Los identificadores técnicos, URLs, nombres de procesos y mensajes de diagnóstico no son textos de interfaz y no se traducen.
