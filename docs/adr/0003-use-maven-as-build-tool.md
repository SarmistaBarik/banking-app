# ADR-0003: Use Maven as build tool

- **Status:** Accepted
- **Date:** 2026-12-20
- **Deciders:** Human (project owner)

## Context

A Java 17 / Spring Boot project needs a build tool. The main candidates are Maven and Gradle.
Automated gates (G3, G4) will run the build, and agents will read and modify the build file.

## Decision

Use **Maven**, with the **Maven Wrapper** (`mvnw`) committed so builds don't depend on a
locally installed Maven version.

Gates will use the standard lifecycle: `./mvnw verify` (compile, unit tests, integration tests,
coverage check via JaCoCo, static analysis plugins).

## Consequences

- **+** Declarative XML with a fixed lifecycle is predictable and easy for agents to reason about and edit safely.
- **+** Widely documented. Spring Initializr default.
- **−** Verbose `pom.xml`. Less flexible than Gradle for custom build logic (not needed here).

## Alternatives considered

- **Gradle (Kotlin DSL):** faster incremental builds and more flexible, but its scripts are code, which gives
  agents more room to make subtle mistakes.
