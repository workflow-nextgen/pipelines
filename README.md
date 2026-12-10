# pipelines

Repositorio central de CI de **Workflow-NextGen**. Contiene workflows reutilizables de GitHub Actions
que invocan el resto de repositorios, igual que un `include:` de GitLab apuntando a un proyecto común.

## Workflows

| Workflow | Para qué sirve |
|---|---|
| `python-ci.yml` | CI para proyectos Python (reutilizable, `workflow_call`) |
| `self-test.yml` | Prueba `python-ci.yml` contra `tests-fixture/` en cada PR de este repo |

## `python-ci.yml`

Tres jobs que corren en paralelo:

| Job | Herramienta | Qué hace |
|---|---|---|
| `lint-pep8` | flake8 | Estilo del código. Lee la configuración de `setup.cfg` del proyecto |
| `sast-bandit` | bandit | Análisis estático de seguridad (excluye `.git`, `.venv`, `tests`) |
| `unit-tests` | pytest | Instala `src/requirements.txt` y ejecuta `bash run_tests.sh` |

### Uso desde otro repositorio

```yaml
name: CI
on:
  pull_request:
  push:
    branches: [main]

permissions:
  contents: read

jobs:
  ci:
    uses: Workflow-NextGen/pipelines/.github/workflows/python-ci.yml@main
```

Los checks aparecerán con el nombre `ci / lint-pep8`, `ci / sast-bandit` y `ci / unit-tests`.

### Parámetros opcionales

```yaml
jobs:
  ci:
    uses: Workflow-NextGen/pipelines/.github/workflows/python-ci.yml@main
    with:
      python-version: "3.11"
      bandit-skip: "B101"
```

| Input | Por defecto | Descripción |
|---|---|---|
| `python-version` | `3.12` | Versión de Python |
| `requirements-file` | `src/requirements.txt` | Ruta de las dependencias |
| `bandit-skip` | `B101,B501` | Reglas de bandit a ignorar |
| `working-directory` | `.` | Directorio del proyecto en el repo |

### Lo que el proyecto debe tener

- `src/requirements.txt` (o la ruta indicada en `requirements-file`)
- `run_tests.sh` en la raíz
- `setup.cfg` con la sección `[flake8]`

El repositorio [`python-skeleton`](https://github.com/Workflow-NextGen/python-skeleton) ya lo trae todo.

## Versionado

Los proyectos usan `@main`, así que reciben siempre la última versión. Un error aquí afecta a todos los
repos a la vez, por eso existe `self-test.yml`. Cuando el workflow esté estable conviene crear un tag
(`git tag v1 && git push origin v1`) y que los proyectos usen `@v1`.

## Proteger `main`

En **Settings → Rulesets** (o *Branches*) sobre `main`:

- Require a pull request before merging
- Require status checks to pass: `self-test / lint-pep8`, `self-test / sast-bandit`, `self-test / unit-tests`
- Block force pushes

## Script: `scripts/Protect-Main.ps1`

Los repos creados desde el template **no heredan** la protección de `main`. Este script crea en un repo
el ruleset `protect-main` con un solo comando, con las mismas reglas que tienen `pipelines` y `python-skeleton`.

### Requisitos

- [GitHub CLI](https://cli.github.com/) (`gh`) instalado y autenticado (`gh auth login`).
- Ser administrador del repositorio.

### Uso

```powershell
# Proyecto creado desde python-skeleton (checks "ci / ...")
.\scripts\Protect-Main.ps1 -Repo Workflow-NextGen/mi-proyecto

# Repo con otro prefijo de checks
.\scripts\Protect-Main.ps1 -Repo Workflow-NextGen/pipelines -Prefix self-test
```

Si PowerShell bloquea la ejecución por la política de scripts:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\Protect-Main.ps1 -Repo Workflow-NextGen/mi-proyecto
```

### Parámetros

| Parámetro | Por defecto | Descripción |
|---|---|---|
| `-Repo` | (obligatorio) | Repositorio en formato `owner/nombre` |
| `-Prefix` | `ci` | Prefijo de los checks: el check final es `<prefijo> / <job>` |
| `-Jobs` | `lint-pep8`, `sast-bandit`, `unit-tests` | Jobs que deben pasar antes del merge |
| `-Approvals` | `0` | Aprobaciones requeridas. Con una sola cuenta, mantener en 0 |

### Qué configura

- Pull Request obligatorio para entrar en `main`.
- Los checks indicados deben pasar, con la rama actualizada respecto a `main`.
- Sin force-push y sin borrado de `main`.
- Sin excepciones: las reglas también aplican a los administradores.

Si el repo ya tiene una regla `protect-main`, el script no hace nada, así que se puede repetir sin riesgo.
Los nombres de los checks deben coincidir con los jobs del workflow; si se añaden jobs nuevos a
`python-ci.yml`, hay que pasarlos con `-Jobs`.

## Qué no incluye (todavía)

No hay lint de Dockerfile, construcción de imágenes, documentación ni despliegue. Si hacen falta, se añaden
como jobs opcionales activados por un `input`, sin afectar a los proyectos existentes.
