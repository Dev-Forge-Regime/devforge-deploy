// A made-up FlowMat for products/try.sh: one person, one project, and the few answers the CRM, the MES and the ERP ask of it. As in the real
// one, the sign-in is a cookie for /api/auth that is good for one refresh, and everything else wants the access token.
import { createServer } from 'node:http'
import { randomUUID } from 'node:crypto'

const project = { projectId: 'p1', projectName: 'Trial', ownerId: 'kim', projectStatus: 'active', timeZone: 'Asia/Seoul' }
const ANSWERS = {
  '/api/users/me': { userId: 'kim', userName: 'Kim' },
  '/api/projects': [project],
  '/api/projects/p1': project,
  '/api/projects/p1/edition': { projectId: 'p1', erp: true, mes: true, flow: true },
  '/api/project-members': [{ projectId: 'p1', userId: 'kim', userName: 'Kim', projectRole: 'owner', memberStatus: 'active' }],
  '/api/holidays': [], '/api/units': [{ unitId: 'ea', unitCode: 'EA' }], '/api/items': [], '/api/partners': [],
}
const refreshes = new Set()
const accesses = new Set()

createServer((request, response) => {
  const path = new URL(request.url, 'http://fake').pathname
  const answer = (status, data, headers = {}) => {
    response.writeHead(status, { 'Content-Type': 'application/json', ...headers })
    response.end(JSON.stringify({ success: status < 400, data, message: status < 400 ? null : 'Refused.' }))
  }
  const signIn = () => {
    const [access, refresh] = [randomUUID(), randomUUID()]
    accesses.add(access)
    refreshes.add(refresh)
    answer(200, { accessToken: access }, { 'Set-Cookie': `flowmat_rt=${refresh}; Path=/api/auth; HttpOnly; SameSite=Lax` })
  }
  const cookie = /flowmat_rt=([\w-]+)/.exec(request.headers.cookie ?? '')?.[1]
  if (!path.startsWith('/api/')) return response.writeHead(200, { 'Content-Type': 'text/html' }).end('<title>made-up FlowMat</title>')
  if (path === '/api/auth/csrf') return answer(200, 'csrf')
  if (path === '/api/auth/login') return signIn()
  if (path === '/api/auth/refresh') return refreshes.delete(cookie) ? signIn() : answer(401, null)
  if (path === '/api/auth/logout') {
    refreshes.delete(cookie)
    return answer(200, null, { 'Set-Cookie': 'flowmat_rt=; Path=/api/auth; Max-Age=0' })
  }
  if (!accesses.has(request.headers.authorization?.replace('Bearer ', ''))) return answer(401, null)
  return path in ANSWERS ? answer(200, ANSWERS[path]) : answer(404, null)
}).listen(8080, '0.0.0.0')
