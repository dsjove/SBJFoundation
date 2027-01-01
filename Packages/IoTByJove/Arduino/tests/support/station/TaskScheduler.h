#pragma once
#include <vector>
#include "Arduino.h"
constexpr int TASK_FOREVER=-1;
class Task;
struct Scheduler{
	std::vector<Task*> tasks;
	Task* current=nullptr;
	Task& currentTask(){return *current;}
	void execute();
};
struct Task{
	uint32_t ms,last=0;
	void(*callback)();
	bool enabled;
	void* lts=nullptr;
	Task(uint32_t period,int,void(*cb)(),Scheduler* s,bool e):ms(period),callback(cb),enabled(e){s->tasks.push_back(this);}
	void setLtsPointer(void* p){lts=p;}
	void* getLtsPointer(){return lts;}
	void enable(){enabled=true;}
	void disable(){enabled=false;}
};
inline void Scheduler::execute(){for(auto*t:tasks){if(t->enabled && uint32_t(millis()-t->last)>=t->ms){t->last=millis();current=t;t->callback();}}}
