import Route from '@ember/routing/route'
import { service } from '@ember/service'
import type RouterService from '@ember/routing/router-service'

/** The guide starts at its landing page: one data set as a list, a table and a board. */
export default class IndexRoute extends Route {
  @service declare router: RouterService

  beforeModel() {
    this.router.replaceWith('/start/introduction.md')
  }
}
