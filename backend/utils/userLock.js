// ponytail: in-process lock, assumes one backend instance; switch to a Mongo transaction if Railway ever runs replicas.
const tails = new Map();

// Runs fn after any earlier call for the same user settles.
function withUserLock(userId, fn) {
  const key = String(userId);
  const run = (tails.get(key) || Promise.resolve()).then(fn);
  const tail = run.catch(() => {});
  tails.set(key, tail);
  tail.then(() => tails.get(key) === tail && tails.delete(key));
  return run;
}

module.exports = { withUserLock };
