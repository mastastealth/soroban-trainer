import { pageTitle } from 'ember-page-title';
import { LinkTo } from '@ember/routing';
import { on } from '@ember/modifier';
import Soroban from 'soroban-trainer/components/soroban';

<template>
  {{pageTitle "Soroban Trainer"}}

  <div class="app-shell {{if this.betaMode.enabled 'beta-mode'}}">
    <header class="app-header {{if this.betaMode.enabled 'beta'}}">
      <div class="brand">
        <LinkTo @route="index" class="brand-link">🧮 Sor</LinkTo>
        <button
          type="button"
          class="brand-o"
          aria-label="Toggle beta mode"
          {{on "click" this.toggleBeta}}
        >o</button>
        <LinkTo @route="index" class="brand-link">ban Trainer</LinkTo>
      </div>
      <nav>
        <LinkTo @route="index">Home</LinkTo>
        <LinkTo @route="assessment">Placement</LinkTo>
      </nav>
    </header>
    <main class="app-main">
      {{outlet}}
    </main>
  </div>

  <Soroban />
</template>
