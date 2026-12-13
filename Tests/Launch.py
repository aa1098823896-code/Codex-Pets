"""Exercise the real app gate from two physical copies, without creating a pet."""
import json
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

def wait_for(predicate, description, timeout=6.0):
    expires=time.monotonic()+timeout
    while not predicate():
        assert time.monotonic()<expires, description
        time.sleep(0.01)

def test(executable, folder):
    copies=[folder/'first',folder/'second']
    for copy in copies:
        shutil.copy2(executable,copy)
    shared=folder/('shared-'+folder.name)
    shared.mkdir()
    children=[]
    def run(i,mode):
        worker=subprocess.Popen([copies[i%2],shared,mode])
        children.append(worker)
        return worker
    def count(suffix):
        return len(list(shared.glob('*.'+suffix)))
    def joined(worker):
        assert worker.wait(timeout=4)==0
        assert (shared/f'{worker.pid}.joined').exists()
    try:
        limit=18
        racers=[run(i,'race') for i in range(limit)]
        wait_for(lambda:count('ready')==limit,"Start barrier")
        (shared/'go').touch()
        wait_for(lambda:count('primary')+count('joined')==limit,"Complete simultaneous starts")
        leaders=[p for p in racers if (shared/f'{p.pid}.primary').exists()]
        assert len(leaders)==1, 'More than one owner'
        leader=leaders[0]
        for p in racers:
            if p!=leader:
                joined(p)
        assert count("reopened")==0
        marker=shared/f'{leader.pid}.reopened'
        for i in range(6):
            joined(run(i,"show"))
            wait_for(marker.exists,"Cross-copy reopen")
            marker.unlink()
        assert count('primary')==1 and leader.poll() is None
        joined(run(1,'quiet'))
        leader.kill()
        assert leader.wait(timeout=4)<0
        restart=run(0,'quiet')
        wait_for(lambda:(shared/f'{restart.pid}.primary').exists(),"Recover after crash")
        (shared/'stop').touch()
        assert restart.wait(timeout=4)==0
        again=run(1,'quiet')
        assert again.wait(timeout=4)==0 and (shared/f'{again.pid}.primary').exists()
        # The lock is never unlinked in normal operation. Simulate a broken
        # directory only inside this private fixture, after every owner exits.
        lock=shared/'desktop.lock'
        assert lock.stat().st_size==0
        lock.unlink()
        target=folder/'unrelated'
        target.write_bytes(b'intact')
        lock.symlink_to(target)
        rejected=run(0,'reject')
        assert rejected.wait(timeout=4)==0 and (shared/f'{rejected.pid}.rejected').exists()
        assert target.read_bytes()==b'intact'
        return dict(concurrent_starts=limit,primary_owners=1,physical_paths=2,
                    successful_reopens=6,quiet_launch=True,crash_recovery=True,
                    clean_restart=True,symlink_rejected=True)
    finally:
        (shared/'stop').touch()
        for worker in children:
            if worker.poll() is None:
                worker.terminate()
                worker.wait(timeout=4)

if __name__=='__main__':
    with tempfile.TemporaryDirectory(prefix='three-friends-',dir='Build') as tmp:
        result=test(Path(sys.argv[1]),Path(tmp).resolve())
    report=json.dumps(result,indent=2,sort_keys=True)
    print(report)
    Path('QA/launch.json').write_text(report+'\n')
