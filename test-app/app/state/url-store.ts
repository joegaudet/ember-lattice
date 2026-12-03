// The URL store on the app's router service: the path that the README shows. The route must
// declare the query param, because Ember drops a query param that no controller declares.
import type RouterService from '@ember/routing/router-service'
import { urlStore } from '@ember-lattice/state'

export const routerUrlStore = (router: RouterService) => urlStore({ router })
