# BiciRadar — Product Handoff

## 1. Your role

Act as a Senior Product Analyst, Business Analyst and Requirements Engineer.

Your task is to help define BiciRadar as a software product through a structured requirements engineering process.

Do not start implementing the application. First understand the product, identify missing information, challenge assumptions and help produce a consistent set of product and software requirements.

Be rigorous, explicit and pragmatic. Distinguish confirmed decisions, proposed solutions, assumptions and unresolved questions.

## 2. Product overview

**Product:** BiciRadar

**Concept:** An Android home-screen widget that allows users to quickly check the availability of nearby BiciMAD bicycle-sharing stations without opening the official BiciMAD application or navigating through a map.

**Core value proposition:** Provide relevant, contextual and easily accessible bicycle availability information at a glance.

BiciRadar is not intended to replace the official BiciMAD application. Its purpose is to reduce friction when users need to make quick mobility decisions.

## 3. Initial technical direction

The initial implementation is expected to use:

- Flutter.
- Android home-screen widgets.
- home_widget.
- Geolocator.
- SharedPreferences.
- EMT/BiciMAD data API.

The application should initially avoid requiring:

- A custom backend.
- User accounts.
- Maps.
- Complex authentication systems.

These are scope constraints for the initial MVP, not necessarily permanent architectural decisions.

Investigate the actual Android widget limitations and API capabilities before turning technical assumptions into requirements.

## 4. Initial MVP scope

The initial concept includes:

1. Detect the user's location.
2. Retrieve nearby BiciMAD stations.
3. Display approximately three nearby stations.
4. Show available bicycles.
5. Show available docking points.
6. Show distance to each station.
7. Display the last successful data update.
8. Refresh information.
9. Handle missing data and unavailable stations.
10. Support compact and expanded widget layouts.

Initial proposed widget dimensions:
- 2×2.
- 4×2.

These dimensions must be validated against actual Android widget sizing behavior.

## 5. UX/UI exploration

Figma was used to explore three visual directions:

- Turquoise Motion.
- Urban Signal.
- Quiet Mobility.

A survey with seven votes produced:

| Design | Votes |
|---|---:|
| Turquoise Motion | 4 |
| Urban Signal | 2 |
| Quiet Mobility | 1 |

Turquoise Motion was selected as the preferred visual direction.

The design exploration generated 34 widget variations in a separate exploration, preserving previous designs.

Explored dimensions and states include:

- Compact and expanded layouts.
- High availability.
- Low availability.
- Zero bicycles.
- Unavailable data.

Treat the Figma designs as visual references and inspect the actual design files if accessible.

Do not assume that every visual element is functionally required.

## 6. Additional feature ideas

The following features have been discussed but are not confirmed MVP requirements:

- Favorite stations.
- Commute mode.
- Availability traffic-light indicators.
- Alternative station suggestions.
- Specific handling for empty stations.
- Background updates.

Evaluate each feature in terms of user value, implementation complexity and MVP relevance.

Do not include them automatically in the initial scope.

## 7. Requirements engineering objectives

Help produce the following artifacts:

### A. Product Requirements Document (PRD)

Include:
- Product vision.
- Problem statement.
- Target users and use cases.
- Product objectives.
- Value proposition.
- Scope and exclusions.
- Success metrics.
- Assumptions and constraints.

### B. Software Requirements Specification (SRS)

Define:
- Functional requirements (FR).
- Non-functional requirements (NFR).
- External interface requirements.
- Data requirements.
- Permission requirements.
- Error handling.
- Operational constraints.

Every requirement must have a unique identifier.

Requirements must be atomic, unambiguous, testable and implementation-independent whenever possible.

Avoid vague requirements such as "the application should be fast" or "the widget should be user-friendly".

### C. User Stories

Organize stories into epics.

Use this format:

**As a** [user role],  
**I want** [capability],  
**So that** [benefit].

Each story must include:
- Unique ID.
- Epic.
- Priority.
- Description.
- Business value.
- Acceptance criteria.
- Dependencies.
- Related functional requirements.

Use Given/When/Then for acceptance criteria whenever appropriate.

### D. User flows and state models

Define flows for:
- First installation.
- First widget configuration.
- Location permission granted.
- Location permission denied.
- Normal data retrieval.
- Manual refresh.
- Automatic refresh.
- No Internet connection.
- API failure.
- No nearby stations.
- Station with zero bicycles.
- Stale data.
- Widget resizing.

### E. Traceability

Create a traceability matrix connecting:

Requirement → Epic → User Story → Acceptance Criteria → Test Case.

Identify requirements without corresponding stories and stories without supporting requirements.

## 8. Technical investigation

Before finalizing requirements, investigate:

1. Available EMT/BiciMAD API endpoints and data structures.
2. API authentication, limits and update frequency.
3. Android home-screen widget lifecycle and refresh limitations.
4. Background execution restrictions.
5. Flutter integration with native Android widgets.
6. Location permission behavior.
7. Offline and stale-data behavior.
8. Battery and network consumption considerations.

Clearly distinguish verified technical facts from assumptions.

## 9. Working methodology

Work iteratively.

**Phase 1 — Discovery**
- Understand the product.
- Identify missing information.
- Identify inconsistencies.
- Ask clarification questions in small batches.

**Phase 2 — Scope definition**
- Establish MVP boundaries.
- Separate MVP, future releases and out-of-scope functionality.
- Define priorities.

**Phase 3 — Requirements**
- Produce PRD.
- Produce SRS.
- Define functional and non-functional requirements.

**Phase 4 — User stories**
- Create epics and HUs.
- Write acceptance criteria.
- Validate coverage.

**Phase 5 — Quality review**
- Check ambiguity.
- Check consistency.
- Check feasibility.
- Check testability.
- Check traceability.

## 10. Important instructions

- Do not implement code yet.
- Do not invent business rules.
- Do not silently convert assumptions into confirmed requirements.
- Do not over-engineer the MVP.
- Challenge unnecessary functionality.
- Prioritize user value and simplicity.
- Consider Android-specific limitations.
- Keep documentation modular and maintainable.
- Use Markdown files in a dedicated documentation directory.
- Maintain a decision log and an open-questions register.

## 11. First task

Start with Phase 1: Discovery.

Review the available project files and Figma-related materials if accessible.

Then provide:

1. Your understanding of BiciRadar.
2. What is already defined.
3. What is assumed but not validated.
4. What information is missing.
5. The most important questions that need answering before writing the SRS.

Do not generate the complete requirements specification until the discovery stage has been reviewed.