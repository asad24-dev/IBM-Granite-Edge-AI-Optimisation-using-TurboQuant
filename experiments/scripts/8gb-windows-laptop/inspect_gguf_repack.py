"""Read GGUF metadata/descriptors only. Never load tensor payloads or execute a model."""
import struct, json, math, pathlib, collections, re
formats={0:'B',1:'b',2:'H',3:'h',4:'I',5:'i',6:'f',7:'?',10:'Q',11:'q',12:'d'}
types={0:('F32',1,4),1:('F16',1,2),2:('Q4_0',32,18),3:('Q4_1',32,20),6:('Q5_0',32,22),7:('Q5_1',32,24),8:('Q8_0',32,34),10:('Q2_K',256,84),11:('Q3_K',256,110),12:('Q4_K',256,144),13:('Q5_K',256,176),14:('Q6_K',256,210)}
def read_model(path):
    rows=[]
    with open(path,'rb') as f:
        def read(fmt):
            size=struct.calcsize('<'+fmt);raw=f.read(size)
            if len(raw)!=size: raise ValueError('Truncated header')
            return struct.unpack('<'+fmt,raw)[0]
        def string(keep=True):
            n=read('Q')
            if n>path.stat().st_size:raise ValueError('Invalid string size')
            if keep:return f.read(n).decode('utf-8')
            f.seek(n,1)
        def value(t,keep=False):
            if t==8:return string(keep)
            if t==9:
                element=read('I');count=read('Q')
                if element in formats:
                    f.seek(count*struct.calcsize('<'+formats[element]),1)
                else:
                    for _ in range(count):value(element)
                return
            if t not in formats:raise ValueError('Unknown metadata type')
            return read(formats[t])
        if f.read(4)!=b'GGUF':raise ValueError('Not GGUF')
        version=read('I')
        if version!=3:raise ValueError('Expected GGUF v3')
        nt,nkv=read('Q'),read('Q');metadata={}
        for _ in range(nkv):
            key=string();t=read('I');keep=key in ('general.architecture','general.alignment','general.name','general.file_type')
            v=value(t,keep)
            if keep:metadata[key]=v
        for _ in range(nt):
            name=string();nd=read('I');dims=[read('Q') for _ in range(nd)];tid=read('I');offset=read('Q')
            typename,block,size=types[tid];elements=math.prod(dims)
            if dims[0]%block:raise ValueError('Invalid quant row size')
            nbytes=elements//block*size
            # Candidate filter; graph/operator mapping is audited separately.
            eligible=typename=='Q4_K' and nd in (2,3) and dims[1]%8==0 and name!='token_embd.weight'
            rows.append(dict(name=name,dims=dims,type_id=tid,type=typename,bytes=nbytes,offset=offset,avx2_q4_candidate=eligible))
        end=f.tell();alignment=metadata.get('general.alignment',32);start=(end+alignment-1)//alignment*alignment
        for i,row in enumerate(sorted(rows,key=lambda x:x['offset'])):
            if start+row['offset']+row['bytes']>path.stat().st_size:raise ValueError('Tensor exceeds file size')
        totals=collections.defaultdict(lambda:dict(count=0,bytes=0,candidate_bytes=0,candidate_count=0))
        for row in rows:
            x=totals[row['type']];x['count']+=1;x['bytes']+=row['bytes']
            if row['avx2_q4_candidate']:x['candidate_bytes']+=row['bytes'];x['candidate_count']+=1
        candidate=sum(x['candidate_bytes'] for x in totals.values())
        return dict(file=path.name,file_bytes=path.stat().st_size,metadata=metadata,descriptors_end=end,data_start=start,tensors=rows,types=dict(totals),candidate_bytes=candidate,candidate_mib=candidate/2**20)
def main():
    import argparse
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--model', action='append', required=True, metavar='LABEL=PATH')
    parser.add_argument('--output', type=pathlib.Path, required=True)
    args=parser.parse_args()
    if args.output.exists(): raise ValueError('Output exists; choose a new output file')
    results={}
    for definition in args.model:
        label, path=definition.split('=',1)
        if not label or label in results: raise ValueError('Duplicate or empty model label')
        results[label]=read_model(pathlib.Path(path))
    args.output.parent.mkdir(parents=True,exist_ok=True)
    args.output.write_text(json.dumps(results,indent=2)+'\n',encoding='utf-8')

if __name__=='__main__':
    main()
